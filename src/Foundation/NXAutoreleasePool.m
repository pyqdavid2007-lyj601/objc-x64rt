// SPDX-License-Identifier: Apache-2.0 AND MIT-0
// Modified by objc-x64rt.
#include <Foundation/Foundation.h>
#include <runtime-sys/sys.h>

// Define the current autorelease pool class
static id defaultPool = nil;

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

  @synchronized([self class]) {
    // Set the previous pool to the current default pool
    _prev = defaultPool;

    // Initialize the tail to nil
    _tail = NULL;

    // Set the current pool as the new default pool
    defaultPool = self;
  }

  // Return success
  return self;
}

- (void)dealloc {
  // Drain the pool before deallocating
  [self drain];

  @synchronized([self class]) {
    // Reset the default pool to the previous one
    defaultPool = _prev;
  }

  // Call superclass dealloc
  [super dealloc];
}

///////////////////////////////////////////////////////////////////////////////
// CLASS METHODS

+ (id)currentPool {
  @synchronized(self) {
    // Return the current autorelease pool
    return defaultPool;
  }
}

///////////////////////////////////////////////////////////////////////////////
// INSTANCE METHODS

- (void)addObject:(id)object {
  if (object == nil) {
    return;
  }
  if (!object_isKindOfClass(object, [NXObject class])) {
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
    NXLog(@"  autorelease retain: [%s] @%p", object_getClassName(object),
          object);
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
      NXLog(@"  autorelease release: [%s] @%p", object_getClassName(object), object);
#endif
      [object release];
    }
  }
}

@end

// GNU codegen sends -drain to close a lexical scope. Explicit NX pools can
// also be drained without closing them (e.g. by the application event loop).
@interface NSAutoreleasePool : NXObject {
  NXAutoreleasePool *_pool;
}
@end

@implementation NSAutoreleasePool
- (id)init {
  self = [super init];
  if (self && !(_pool = [[NXAutoreleasePool alloc] init])) {
    [self release];
    return nil;
  }
  return self;
}
- (void)drain {
  [self release];
}
- (void)dealloc {
  [_pool release];
  [super dealloc];
}
@end
