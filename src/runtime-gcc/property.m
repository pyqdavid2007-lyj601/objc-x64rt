// SPDX-License-Identifier: MIT-0
#include <Block.h>
#include <objc/objc.h>
#include <Foundation/Retain+Protocol.h>

extern void *_NSConcreteGlobalBlock[], *_NSConcreteStackBlock[], *_NSConcreteMallocBlock[];

static BOOL is_block(id object) {
  void *isa = object_getClass(object);
  return isa == _NSConcreteGlobalBlock || isa == _NSConcreteStackBlock ||
         isa == _NSConcreteMallocBlock;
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

  id old;
  if (atomic) {
    old = __atomic_exchange_n((void **)slot, (void *)owned, __ATOMIC_ACQ_REL);
  } else {
    old = *slot;
    *slot = owned;
  }
  if (is_block(old))
    _Block_release(old);
  else
    [(id<RetainProtocol>)old release];
}
