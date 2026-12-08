// SPDX-License-Identifier: MIT-0
#pragma once
#include <objc/runtime.h>

extern void *_NSConcreteGlobalBlock[], *_NSConcreteStackBlock[], *_NSConcreteMallocBlock[];

static inline BOOL is_block(id object) {
  void *isa = object_getClass(object);
  return isa == _NSConcreteGlobalBlock || isa == _NSConcreteStackBlock ||
         isa == _NSConcreteMallocBlock;
}

#ifdef __OBJC__
#include <objc/objc.h>
#include <Foundation/Retain+Protocol.h>
@interface NXRuntimeBlock : Object <RetainProtocol>
@end
#endif
