// SPDX-License-Identifier: MIT-0
#include "blocks.h"
#include <Block.h>
#include <objc/objc.h>
#include <Foundation/Retain+Protocol.h>
#include "arc.h"
#include <string.h>

id objc_getProperty(id self, SEL selector OBJC_UNUSED, ptrdiff_t offset, BOOL atomic) {
  id *slot = (id *)((char *)self + offset);
  if (!atomic)
    return *slot;
  id value;
  @synchronized((id)slot) { value = objc_retain(*slot); }
  return objc_autorelease(value);
}

static void copy_struct(void *destination, const void *source, ptrdiff_t size,
                        BOOL atomic, const void *slot) {
  if (atomic) objc_sync_enter((id)slot);
  memmove(destination, source, size);
  if (atomic) objc_sync_exit((id)slot);
}

void objc_getPropertyStruct(void *dst, const void *src, ptrdiff_t size, BOOL atomic,
                            BOOL strong OBJC_UNUSED) {
  copy_struct(dst, src, size, atomic, src);
}

void objc_setPropertyStruct(void *dst, const void *src, ptrdiff_t size, BOOL atomic,
                            BOOL strong OBJC_UNUSED) {
  copy_struct(dst, src, size, atomic, dst);
}

void objc_setProperty(id self, SEL selector OBJC_UNUSED, ptrdiff_t offset,
                      id value, BOOL atomic, BOOL copy) {
  id *slot = (id *)((char *)self + offset);
  id owned;
  if (is_block(value))
    owned = _Block_copy(value);
  else if (copy)
    owned = [value copy];
  else
    owned = [(id<RetainProtocol>)value retain];
  if (value && !owned)
    return;

  if (atomic) objc_sync_enter((id)slot);
  id old = *slot;
  *slot = owned;
  if (atomic) objc_sync_exit((id)slot);
  if (is_block(old))
    _Block_release(old);
  else
    [(id<RetainProtocol>)old release];
}

void objc_setProperty_atomic(id self, SEL sel, id value, ptrdiff_t offset) {
  objc_setProperty(self, sel, offset, value, YES, NO);
}
void objc_setProperty_atomic_copy(id self, SEL sel, id value, ptrdiff_t offset) {
  objc_setProperty(self, sel, offset, value, YES, YES);
}
void objc_setProperty_nonatomic(id self, SEL sel, id value, ptrdiff_t offset) {
  objc_setProperty(self, sel, offset, value, NO, NO);
}
void objc_setProperty_nonatomic_copy(id self, SEL sel, id value, ptrdiff_t offset) {
  objc_setProperty(self, sel, offset, value, NO, YES);
}

typedef void (*copy_cpp_value)(void *, const void *);
void objc_getCppObjectAtomic(void *dst, const void *src, copy_cpp_value construct) {
  @synchronized((id)src) { construct(dst, src); }
}
void objc_setCppObjectAtomic(void *dst, const void *src, copy_cpp_value assign) {
  @synchronized((id)dst) { assign(dst, src); }
}
