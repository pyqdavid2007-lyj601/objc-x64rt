// SPDX-License-Identifier: Apache-2.0 AND MIT-0
// Modified by objc-x64rt.
#include <Foundation/Foundation.h>
#include <runtime-sys/sys.h>
#include "../runtime-gcc/weak.h"
#include "../runtime-gcc/lifecycle.h"
#include "../runtime-gcc/api.h"
#include "../runtime-gcc/blocks.h"
#include <Block.h>
#include <string.h>

static void free_from_zone(void *zone, id object) { [(NXZone *)zone free:object]; }

static void clear_weak_reference(NXWeakReference **slot) {
  NXWeakReference *reference = *slot;
  if (reference) {
    *slot = nil;
    reference->_object = nil;
    [reference release];
  }
}

@implementation NXObject

///////////////////////////////////////////////////////////////////////////////
// NATIVE WEAK REFERENCES

static struct NXWeakSlot **weak_head(id object) {
  Class cls = object_getClass(object);
  if (!cls || (__objc_flags(cls) & objc_class_flag_meta) || cls == (Class)_NSConcreteGlobalBlock ||
      strcmp(class_getName(cls), "NXConstantString") == 0) return NULL;
  if (cls == (Class)_NSConcreteMallocBlock) return __objc_block_weak_slots(object);
  return &((NXObject *)object)->_weakSlots;
}

// Only registered, non-nil locations have a node in their target's list.
static struct NXWeakSlot **find_weak_slot(struct NXWeakSlot **link, id *location) {
  while (*link && (*link)->address != location)
    link = &(*link)->next;
  return link;
}

static id store_weak_locked(id *location, NXObject *target) {
  struct NXWeakSlot **head = weak_head(target);
  if (head) {
    bool alive = object_getClass(target) == (Class)_NSConcreteMallocBlock ?
                 __objc_block_alive(target) : __atomic_load_n(&target->_retain, __ATOMIC_ACQUIRE) != 0;
    if (!alive) { head = NULL; target = nil; }
  }
  NXObject *old = *location;
  if (old == target)
    return target;

  struct NXWeakSlot *slot = NULL;
  struct NXWeakSlot **old_head = weak_head(old);
  if (old_head) {
    struct NXWeakSlot **link = find_weak_slot(old_head, location);
    slot = *link;
    *link = slot->next;
  }
  if (head) {
    if (!slot) {
      slot = sys_malloc(sizeof(*slot));
      if (!slot) {
        sys_panicf("Cannot register weak reference");
        return nil;
      }
    }
    slot->address = location;
    slot->next = *head;
    *head = slot;
  } else {
    sys_free(slot);
  }
  *location = target;
  return target;
}

id objc_storeWeak(id *location, id value) {
  Class cls = object_getClass(value);
  BOOL supported = cls && (((__objc_flags(cls) & objc_class_flag_meta) && !(__objc_flags((Class)value) & objc_class_flag_dynamic)) ||
      cls == (Class)_NSConcreteGlobalBlock || cls == (Class)_NSConcreteMallocBlock ||
      cls == [NXConstantString class] || object_isKindOfClass(value, [NXObject class]));
  __objc_lock_weak_slots();
  id result = store_weak_locked(location, supported ? value : nil);
  __objc_unlock_weak_slots();
  return result;
}

id objc_initWeak(id *location, id value) {
  *location = nil;
  return objc_storeWeak(location, value);
}

void objc_destroyWeak(id *location) {
  objc_storeWeak(location, nil);
}

void objc_copyWeak(id *destination, id *source) {
  __objc_lock_weak_slots();
  *destination = nil;
  store_weak_locked(destination, *source);
  __objc_unlock_weak_slots();
}

void objc_moveWeak(id *destination, id *source) {
  __objc_lock_weak_slots();
  NXObject *target = *source;
  struct NXWeakSlot **head = weak_head(target);
  if (head)
    (*find_weak_slot(head, source))->address = destination;
  *destination = target;
  *source = nil;
  __objc_unlock_weak_slots();
}

id objc_loadWeakRetained(id *location) {
  __objc_lock_weak_slots();
  NXObject *target = *location;
  if (object_getClass(target) == (Class)_NSConcreteMallocBlock) {
    _Block_copy(target);
  } else if (weak_head(target)) {
    size_t owners = __atomic_load_n(&target->_retain, __ATOMIC_RELAXED);
    while (owners && !__atomic_compare_exchange_n(&target->_retain, &owners, owners + 1,
                                                  false, __ATOMIC_ACQUIRE, __ATOMIC_RELAXED)) {
    }
    if (!owners)
      target = nil;
  }
  __objc_unlock_weak_slots();
  return target;
}

id objc_loadWeak(id *location) {
  return [objc_loadWeakRetained(location) autorelease];
}

static void clear_native_weak_slots(NXObject *target) {
  __objc_lock_weak_slots();
  __objc_clear_weak_slots(&target->_weakSlots);
  __objc_unlock_weak_slots();
}

///////////////////////////////////////////////////////////////////////////////
// LIFECYCLE

/**
 * @brief Allocates a new instance of object in the default memory zone.
 */
+ (id)alloc {
  return [self allocWithZone:nil];
}

/**
 * @brief Allocates a new instance of object in a specific zone.
 */
+ (id)allocWithZone:(NXZone *)zone {
  if (zone == nil) {
    zone = [NXZone defaultZone]; // Use the default zone if none is provided
    objc_assert(zone);           // Abort if no default zone is available
  }
  size_t size = class_getInstanceSize(self);
  size_t alignment = __objc_instance_alignment(self);
  id instance = alignment > _Alignof(max_align_t) ? [zone allocWithSize:size alignment:alignment]
                                                  : [zone allocWithSize:size];
  if (instance) {
    sys_memset(instance, 0, size);
    object_setClass(instance, self);
    ((NXObject *)instance)->_zone = zone; // Set the zone for the instance
    ((NXObject *)instance)->_retain = 1;  // Retain the instance
    return __objc_construct_instance(instance, zone, free_from_zone);
  }
  return instance;
}

/**
 * @brief Deallocate the object, freeing its memory.
 * @warning This method intentionally does NOT call [super dealloc] to prevent
 * double-free.
 */
#ifdef __clang__
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wobjc-missing-super-calls"
#endif
- (void)dealloc {
  // If this is an NXZone class, then we simply return, since the zone will
  // handle deallocation.
  if (object_isKindOfClass(self, [NXZone class])) {
    __atomic_store_n(&_retain, 0, __ATOMIC_RELEASE);
    clear_native_weak_slots(self);
    clear_weak_reference(&_weakReference);
    objc_destructInstance(self);
    return;
  }
  if (!_zone) {
    sys_panicf("Object dealloc called without a zone");
  }
  if (_retain != 0) {
    sys_panicf("[NXObject dealloc] called with retain count %zu", _retain);
  }
  if (self != _zone) {
    [_zone free:objc_destructInstance(self)];
  }
}
#ifdef __clang__
#pragma clang diagnostic pop
#endif

///////////////////////////////////////////////////////////////////////////////
// INSTANCE METHODS

/**
 * @brief Increases the retain count of the receiver.
 */
- (id)retain {
  @synchronized(self) {
    __atomic_add_fetch(&_retain, 1, __ATOMIC_RELAXED);
  }
  return self;
}

/**
 * @brief Decreases the retain count of the receiver.
 */
- (void)release {
  @synchronized(self) {
    size_t previous = __atomic_fetch_sub(&_retain, 1, __ATOMIC_ACQ_REL);
    if (previous == 0) {
      sys_panicf("[%s release] called with retain count of zero",
                 object_getClassName(self));
      return;
    }
    if (previous == 1) {
      clear_native_weak_slots(self);
      clear_weak_reference(&_weakReference);
      [self dealloc];
    }
  }
}

/**
 * @brief Adds the receiver to the autorelease pool.
 */
- (id)autorelease {
  NXAutoreleasePool *pool = [NXAutoreleasePool currentPool];
  if (pool == nil) {
    sys_panicf(
        "[NXObject autorelease] called without an active autorelease pool");
    return nil;
  }
  [pool addObject:self]; // Add the object to the current autorelease pool
  return self;
}

- (NXWeakReference *)weakReference {
  if (!__atomic_load_n(&_retain, __ATOMIC_ACQUIRE))
    return nil;
  if (!_weakReference) {
    _weakReference = [[NXWeakReference alloc] init];
    if (!_weakReference)
      return nil;
    _weakReference->_object = self;
  }
  return [[_weakReference retain] autorelease];
}

@end

@implementation NXWeakReference
- (NXObject *)object {
  return _object;
}
@end

@implementation Object (Description)

- (NXString *)description {
  return [[[NXString alloc] initWithCString:object_getClassName(self)]
      autorelease];
}

+ (NXString *)description {
  return [[[NXString alloc] initWithCString:class_getName(self)] autorelease];
}

@end
