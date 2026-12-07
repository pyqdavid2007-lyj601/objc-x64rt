// SPDX-License-Identifier: Apache-2.0 AND MIT-0
// Modified by objc-x64rt.
#include <Foundation/Foundation.h>
#include <runtime-sys/sys.h>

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

struct NXWeakSlot {
  id *address;
  struct NXWeakSlot *next;
};

static bool weak_slots_locked;

static void lock_weak_slots(void) {
  while (__atomic_test_and_set(&weak_slots_locked, __ATOMIC_ACQUIRE)) {
  }
}

static void unlock_weak_slots(void) {
  __atomic_clear(&weak_slots_locked, __ATOMIC_RELEASE);
}

// Only registered, non-nil locations have a node in their target's list.
static struct NXWeakSlot **find_weak_slot(NXObject *target, id *location) {
  struct NXWeakSlot **link = &target->_weakSlots;
  while (*link && (*link)->address != location)
    link = &(*link)->next;
  return link;
}

static id store_weak_locked(id *location, NXObject *target) {
  if (target && !__atomic_load_n(&target->_retain, __ATOMIC_ACQUIRE))
    target = nil;
  NXObject *old = *location;
  if (old == target)
    return target;

  struct NXWeakSlot *slot = NULL;
  if (old) {
    struct NXWeakSlot **link = find_weak_slot(old, location);
    slot = *link;
    *link = slot->next;
  }
  if (target) {
    if (!slot) {
      slot = sys_malloc(sizeof(*slot));
      if (!slot) {
        sys_panicf("Cannot register weak reference");
        return nil;
      }
    }
    slot->address = location;
    slot->next = target->_weakSlots;
    target->_weakSlots = slot;
  } else {
    sys_free(slot);
  }
  *location = target;
  return target;
}

id objc_storeWeak(id *location, id value) {
  NXObject *target = value && object_isKindOfClass(value, [NXObject class]) ? value : nil;
  lock_weak_slots();
  id result = store_weak_locked(location, target);
  unlock_weak_slots();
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
  lock_weak_slots();
  *destination = nil;
  store_weak_locked(destination, *source);
  unlock_weak_slots();
}

void objc_moveWeak(id *destination, id *source) {
  lock_weak_slots();
  NXObject *target = *source;
  if (target)
    (*find_weak_slot(target, source))->address = destination;
  *destination = target;
  *source = nil;
  unlock_weak_slots();
}

id objc_loadWeakRetained(id *location) {
  lock_weak_slots();
  NXObject *target = *location;
  if (target) {
    size_t owners = __atomic_load_n(&target->_retain, __ATOMIC_RELAXED);
    while (owners && !__atomic_compare_exchange_n(&target->_retain, &owners, owners + 1,
                                                  false, __ATOMIC_ACQUIRE, __ATOMIC_RELAXED)) {
    }
    if (!owners)
      target = nil;
  }
  unlock_weak_slots();
  return target;
}

id objc_loadWeak(id *location) {
  return [objc_loadWeakRetained(location) autorelease];
}

static void clear_native_weak_slots(NXObject *target) {
  lock_weak_slots();
  while (target->_weakSlots) {
    struct NXWeakSlot *slot = target->_weakSlots;
    target->_weakSlots = slot->next;
    *slot->address = nil;
    sys_free(slot);
  }
  unlock_weak_slots();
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
  id instance = [zone allocWithSize:size];
  if (instance) {
    sys_memset(instance, 0, size);
    object_setClass(instance, self);
    ((NXObject *)instance)->_zone = zone; // Set the zone for the instance
    ((NXObject *)instance)->_retain = 1;  // Retain the instance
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
    return;
  }
  if (!_zone) {
    sys_panicf("Object dealloc called without a zone");
  }
  if (_retain != 0) {
    sys_panicf("[NXObject dealloc] called with retain count %zu", _retain);
  }
  if (self != _zone) {
    [_zone free:self]; // Free the memory in the zone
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
