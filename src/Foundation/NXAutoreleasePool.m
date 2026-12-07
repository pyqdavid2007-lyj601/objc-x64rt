// SPDX-License-Identifier: Apache-2.0 AND MIT-0
// Modified by objc-x64rt.
#include <Foundation/Foundation.h>
#include <runtime-sys/sys.h>
#include "../runtime-gcc/arc.h"
#include "../runtime-gcc/blocks.h"

struct NXPoolPage {
  struct NXPoolPage *previous;
  size_t used;
  id objects[32];
};

@implementation NXAutoreleasePool

///////////////////////////////////////////////////////////////////////////////
// LIFECYCLE

- (id)init {
  self = [super init];
  if (self == nil) {
    return nil;
  }

  sys_thread_state_t *thread = sys_thread_current();
  // A root links to itself; nil marks a pool that is no longer on the stack.
  _prev = thread->autorelease_pool ? thread->autorelease_pool : self;
  _tail = NULL;
  thread->autorelease_pool = self;

  // Return success
  return self;
}

- (void)drainForPop {
  [self drain];
}

static void close_through(NXAutoreleasePool *last) {
  sys_thread_state_t *thread = sys_thread_current();
  for (;;) {
    NXAutoreleasePool *top = thread->autorelease_pool;
    [top drainForPop];
    thread->autorelease_pool = top->_prev == top ? nil : top->_prev;
    top->_prev = nil;
    if (top == last)
      return;
    [top release];
  }
}

- (void)dealloc {
  if (_prev)
    close_through(self);
  else if (_tail)
    [self drainForPop];
  [super dealloc];
}

///////////////////////////////////////////////////////////////////////////////
// CLASS METHODS

+ (id)currentPool {
  return sys_thread_current()->autorelease_pool;
}

///////////////////////////////////////////////////////////////////////////////
// INSTANCE METHODS

- (void)addObject:(id)object {
  if (object == nil) {
    return;
  }
  if (is_block(object)) {
    if (object_getClass(object) != (Class)_NSConcreteMallocBlock)
      return;
  } else if (!object_isKindOfClass(object, [NXObject class])) {
    sys_panicf(
        "Attempting to add a non-NXObject instance to the autorelease pool: %s",
        object_getClassName(object));
    return;
  }

  @synchronized(self) {
    if (!_tail || _tail->used == sizeof(_tail->objects) / sizeof(id)) {
      struct NXPoolPage *page = sys_malloc(sizeof(*page));
      if (!page) {
        sys_panicf("Cannot grow autorelease pool");
        return;
      }
      page->previous = _tail;
      page->used = 0;
      _tail = page;
    }
#ifdef DEBUG
    NXLog(@"  autorelease retain: [%s] @%p",
          is_block(object) ? "Block" : object_getClassName(object), object);
#endif
    _tail->objects[_tail->used++] = object;
  }
}

- (void)drain {
  @synchronized(self) {
    // Release all objects in the current pool, from tail to head
    while (_tail) {
      id object = _tail->objects[--_tail->used];
      if (!_tail->used) {
        struct NXPoolPage *page = _tail;
        _tail = page->previous;
        sys_free(page);
      }
#ifdef DEBUG
      NXLog(@"  autorelease release: [%s] @%p",
            is_block(object) ? "Block" : object_getClassName(object), object);
#endif
      objc_release(object);
    }
  }
}

@end

void *objc_autoreleasePoolPush(void) {
  return [[NXAutoreleasePool alloc] init];
}

void objc_autoreleasePoolPop(void *pool) {
  if (pool)
    close_through(pool);
  [(NXAutoreleasePool *)pool release];
}

id objc_autorelease(id object) {
  if (!is_block(object))
    return [object autorelease];
  if (object_getClass(object) == (Class)_NSConcreteMallocBlock) {
    NXAutoreleasePool *pool = [NXAutoreleasePool currentPool];
    if (!pool)
      sys_panicf("Cannot autorelease Block without an active autorelease pool");
    [pool addObject:object];
  }
  return object;
}

id objc_autoreleaseReturnValue(id object) {
  return objc_autorelease(object);
}

id objc_retainAutorelease(id object) {
  return objc_autorelease(objc_retain(object));
}

id objc_retainAutoreleaseReturnValue(id object) {
  return objc_retainAutorelease(object);
}

// GNU codegen sends -drain to close a lexical scope. Explicit NX pools can
// also be drained without closing them (e.g. by the application event loop).
@interface NSAutoreleasePool : NXAutoreleasePool
@end

@implementation NSAutoreleasePool
- (id)init {
  self = [super init];
  // The marker and its public currentPool are consecutive entries; popping
  // the marker owns the release of both, even if GNU code never sends -drain.
  if (self && ![[NXAutoreleasePool alloc] init]) {
    [self release];
    return nil;
  }
  return self;
}
- (void)drain {
  objc_autoreleasePoolPop(self);
}
- (void)drainForPop {
  [super drain];
}
@end
