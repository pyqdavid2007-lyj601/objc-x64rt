// SPDX-License-Identifier: Apache-2.0 AND MIT-0
// Modified by objc-x64rt.
#include <objc/objc.h>
#include "lifecycle.h"

static void free_object(void *context OBJC_UNUSED, id object) { objc_free(object); }

@implementation Object

+ (void)initialize {
  // No-op
}

+ (id)retain { return self; }
+ (void)release {}
+ (id)autorelease { return self; }

+ (id)alloc {
  size_t alignment = __objc_instance_alignment(self);
  size_t size = class_getInstanceSize(self);
  id obj = alignment > _Alignof(max_align_t) ? objc_malloc_aligned(size, alignment) : objc_malloc(size);
  if (obj) {
    sys_memset(obj, 0, class_getInstanceSize(self));
    object_setClass(obj, self);
    return __objc_construct_instance(obj, NULL, free_object);
  }
  return obj;
}

- (id)init {
  return self;
}

- (void)dealloc {
  objc_free(objc_destructInstance(self));
}

- (Class)class {
  return object_getClass(self);
}

+ (Class)class {
  return self;
}

- (Class)superclass {
  return object_getSuperclass(self);
}

+ (Class)superclass {
  return class_getSuperclass(self);
}

+ (const char *)name {
  return class_getName(self);
}

- (BOOL)isEqual:(id)anObject {
  return self == anObject;
}

- (BOOL)isKindOfClass:(Class)cls {
  return object_isKindOfClass(self, cls);
}

/**
 * @brief Checks if the class conforms to a protocol.
 */
+ (BOOL)conformsTo:(Protocol *)aProtocolObject {
  return class_conformsTo(self, (objc_protocol_t *)aProtocolObject);
}

/**
 * @brief Checks if the receiver's class conforms to a protocol.
 */
- (BOOL)conformsTo:(Protocol *)aProtocolObject {
  return class_conformsTo(object_getClass(self),
                          (objc_protocol_t *)aProtocolObject);
}

/**
 * @brief Checks if the receiver responds to a selector.
 */
- (BOOL)respondsToSelector:(SEL)aSelector {
  return object_respondsToSelector(self, aSelector);
}

+ (BOOL)resolveInstanceMethod:(SEL)selector { return NO; }
+ (BOOL)resolveClassMethod:(SEL)selector { return NO; }
- (IMP)forwardingImplementationForSelector:(SEL)selector { return NULL; }
+ (IMP)forwardingImplementationForSelector:(SEL)selector { return NULL; }
@end
