// SPDX-License-Identifier: MIT-0
#pragma once
#include <objc/runtime.h>

extern void *_NSConcreteGlobalBlock[], *_NSConcreteStackBlock[], *_NSConcreteMallocBlock[];

static inline BOOL is_block(id object) {
  void *isa = object_getClass(object);
  return isa == _NSConcreteGlobalBlock || isa == _NSConcreteStackBlock ||
         isa == _NSConcreteMallocBlock;
}
