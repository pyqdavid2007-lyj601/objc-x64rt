// SPDX-License-Identifier: MIT-0
#include "weak.h"
#include "api.h"
#include "blocks.h"
#include <Block.h>
#include <Foundation/Retain+Protocol.h>
#include <objc/mutex.h>
#include <runtime-sys/sys.h>
#include <string.h>

extern void *_NSConcreteGlobalBlock[32];
void *_NSConcreteMallocBlock[32] = {0};

@implementation NXRuntimeBlock
+ (void)load {
  Class concrete[] = {(Class)_NSConcreteStackBlock, (Class)_NSConcreteGlobalBlock,
                      (Class)_NSConcreteMallocBlock};
  const char *names[] = {"StackBlock", "GlobalBlock", "MallocBlock"};
  for (unsigned i = 0; i < 3; ++i) {
    concrete[i]->name = names[i];
    concrete[i]->superclass = self;
    concrete[i]->metaclass = object_getClass((id)self);
    concrete[i]->info = objc_class_flag_resolved;
  }
}
- (id)retain { return _Block_copy(self); }
- (id)copy { return _Block_copy(self); }
- (void)release { _Block_release(self); }
@end

// Clang's Blocks ABI: the helper pair follows the size only when flagged.
enum { HAS_HELPERS = 1 << 25, BYREF_ON_HEAP = 1 << 24 };
enum { FIELD_OBJECT = 3, FIELD_BLOCK = 7, FIELD_BYREF = 8, BYREF_CALLER = 128 };

struct descriptor {
  unsigned long reserved, size;
  void (*copy)(void *, const void *);
  void (*dispose)(const void *);
};

struct block {
  void *isa;
  int flags, reserved;
  void (*invoke)(void *, ...);
  const struct descriptor *descriptor;
};

struct byref {
  void *isa;
  struct byref *forwarding;
  int flags, size;
};

struct byref_helpers {
  void (*keep)(struct byref *, struct byref *);
  void (*dispose)(struct byref *);
};

// Keep the reference count outside the compiler-owned layout.
struct allocation {
  void *base;
  struct NXWeakSlot *weak;
  uint32_t owners;
};

static void *allocate(const void *source, size_t size, uint32_t owners) {
  size_t alignment = _Alignof(max_align_t);
  while (alignment <= size / 2 && !((uintptr_t)source & (alignment * 2 - 1)))
    alignment *= 2;
  size_t overhead = sizeof(struct allocation) + alignment - 1;
  if (size > SIZE_MAX - overhead) return NULL;
  char *base = sys_malloc(overhead + size);
  if (!base) return NULL;
  uintptr_t payload = (uintptr_t)(base + overhead) & ~(uintptr_t)(alignment - 1);
  *((struct allocation *)payload - 1) = (struct allocation){base, NULL, owners};
  return (void *)payload;
}

static struct allocation *storage(const void *payload) {
  return (struct allocation *)payload - 1;
}

struct NXWeakSlot **__objc_block_weak_slots(id block) {
  return &storage(block)->weak;
}

bool __objc_block_alive(id block) {
  return __atomic_load_n(&storage(block)->owners, __ATOMIC_ACQUIRE) != 0;
}

static void discard_incomplete_copy(void **payload) {
  if (*payload)
    sys_free(storage(*payload)->base);
}

static void retain_storage(const void *payload) {
  __atomic_add_fetch(&storage(payload)->owners, 1, __ATOMIC_RELAXED);
}

static bool last_owner(const void *payload) {
  return __atomic_sub_fetch(&storage(payload)->owners, 1, __ATOMIC_ACQ_REL) == 0;
}

static void copy_capture_bytes(void *dst, const void *src, size_t size) {
  // A target may zero a captured slot during the shallow copy, before Clang's
  // copy helper registers the destination. Run the helper outside this lock.
  __objc_lock_weak_slots();
  memcpy(dst, src, size);
  __objc_unlock_weak_slots();
}

void *_Block_copy(const void *value) {
  const struct block *source = value;
  if (!source || source->isa == _NSConcreteGlobalBlock)
    return (void *)value;
  if (source->isa == _NSConcreteMallocBlock) {
    retain_storage(source);
    return (void *)value;
  }

  struct block *copy = allocate(source, source->descriptor->size, 1);
  if (!copy)
    return NULL;
  copy_capture_bytes(copy, source, source->descriptor->size);
  copy->isa = _NSConcreteMallocBlock;
  if (copy->flags & HAS_HELPERS) {
    __attribute__((cleanup(discard_incomplete_copy))) void *pending = copy;
    copy->descriptor->copy(copy, source);
    pending = NULL;
  }
  return copy;
}

void _Block_release(const void *value) {
  const struct block *block = value;
  if (!block || block->isa != _NSConcreteMallocBlock)
    return;
  __objc_lock_weak_slots();
  bool last = last_owner(block);
  if (last) __objc_clear_weak_slots(&storage(block)->weak);
  __objc_unlock_weak_slots();
  if (last) {
    objc_removeAssociatedObjects((id)value);
    if (block->flags & HAS_HELPERS)
      block->descriptor->dispose(block);
    sys_free(storage(block)->base);
  }
}

static void dispose_byref(struct byref *cell) {
  if (cell->flags & HAS_HELPERS)
    ((struct byref_helpers *)(cell + 1))->dispose(cell);
  sys_free(storage(cell)->base);
}

static void unlock_byref(struct byref **source) { objc_sync_exit((id)*source); }

static struct byref *copy_byref(struct byref *source) {
  // A weak keep helper moves the slot out of the stack cell. Only the first
  // copier may run it; a losing speculative copy cannot undo that move.
  objc_sync_enter((id)source);
  __attribute__((cleanup(unlock_byref))) struct byref *locked = source;
  struct byref *cell = __atomic_load_n(&source->forwarding, __ATOMIC_ACQUIRE);
  if (!(cell->flags & BYREF_ON_HEAP)) {
    // One owner is the defining scope, the other is the escaping Block.
    struct byref *copy = allocate(source, source->size, 2);
    if (!copy) {
      sys_panicf("Cannot copy __block variable");
      return NULL;
    }
    copy->isa = source->isa;
    copy->forwarding = copy;
    copy->flags = source->flags | BYREF_ON_HEAP;
    copy->size = source->size;
    copy_capture_bytes(copy + 1, source + 1, source->size - sizeof(*source));
    if (copy->flags & HAS_HELPERS) {
      __attribute__((cleanup(discard_incomplete_copy))) void *pending = copy;
      ((struct byref_helpers *)(copy + 1))->keep(copy, source);
      pending = NULL;
    }
    cell = copy;
    __atomic_store_n(&source->forwarding, cell, __ATOMIC_RELEASE);
  } else {
    retain_storage(cell);
  }
  return cell;
}

void _Block_object_assign(void *destination, const void *value, int flags) {
  void *result = (void *)value;
  if (!(flags & BYREF_CALLER)) {
    switch (flags) {
    case FIELD_OBJECT:
      result = [(id<RetainProtocol>)value retain];
      break;
    case FIELD_BLOCK:
      result = _Block_copy(value);
      if (value && !result)
        sys_panicf("Cannot copy captured Block");
      break;
    case FIELD_BYREF:
      result = copy_byref(result);
      break;
    }
  }
  // Under MRC, moving a __block object/block pointer does not retain it.
  *(void **)destination = result;
}

void _Block_object_dispose(const void *value, int flags) {
  switch (flags) {
  case FIELD_OBJECT:
    [(id<RetainProtocol>)value release];
    break;
  case FIELD_BLOCK:
    _Block_release(value);
    break;
  case FIELD_BYREF: {
    struct byref *cell = __atomic_load_n(&((struct byref *)value)->forwarding,
                                         __ATOMIC_ACQUIRE);
    if ((cell->flags & BYREF_ON_HEAP) && last_owner(cell)) {
      dispose_byref(cell);
    }
    break;
  }
  }
}
