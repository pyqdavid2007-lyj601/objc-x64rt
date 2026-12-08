// SPDX-License-Identifier: MIT-0
#include "lifecycle.h"
#include "class.h"
#include "hash.h"

struct construction {
  id object;
  Class finished;
  void *context;
  void (*free_storage)(void *, id);
};

size_t __objc_instance_alignment(Class cls) {
  size_t alignment = _Alignof(max_align_t);
  for (; cls; cls = cls->superclass) {
    Method getter = __objc_hash_lookup(cls->metaclass, "__objcxxInstanceAlignment");
    size_t required = getter ? ((size_t (*)(Class, SEL))method_getImplementation(getter))(cls, method_getName(getter)) : 0;
    if ((__objc_flags(cls) & objc_class_flag_dynamic) && (uintptr_t)cls->extra_data > required)
      required = (uintptr_t)cls->extra_data;
    if (required > alignment) alignment = required;
  }
  return alignment;
}

static BOOL construct(Class cls, struct construction *state) {
  if (!cls) return YES;
  if (!construct(cls->superclass, state)) return NO;
  Method guarded = __objc_hash_lookup(cls, "__objcxxConstructIvars");
  if (guarded) {
    ((void (*)(id, SEL))method_getImplementation(guarded))(state->object, method_getName(guarded));
  } else {
    Method method = __objc_hash_lookup(cls, ".cxx_construct");
    if (method && !method_getImplementation(method)(state->object, method_getName(method))) return NO;
  }
  state->finished = cls;
  return YES;
}

static void rollback(struct construction *state) {
  if (!state->object) return;
  __objc_destruct_from(state->object, state->finished);
  objc_removeAssociatedObjects(state->object);
  state->free_storage(state->context, state->object);
}

id __objc_construct_instance(id object, void *context, void (*free_storage)(void *, id)) {
  __attribute__((cleanup(rollback))) struct construction state = {object, Nil, context, free_storage};
  if (!construct(object_getClass(object), &state)) return nil;
  state.object = nil;
  return object;
}
