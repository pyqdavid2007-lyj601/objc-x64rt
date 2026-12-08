// SPDX-License-Identifier: MIT-0
#include "arc.h"
#include "blocks.h"
#include <Block.h>
#include <Foundation/Retain+Protocol.h>

@protocol RuntimeAutorelease
- (id)autorelease;
@end

id objc_retainBlock(id block) {
  return _Block_copy(block);
}

id objc_retain(id object) {
  if (is_block(object)) {
    if (object_getClass(object) == (Class)_NSConcreteMallocBlock)
      _Block_copy(object);
    return object;
  }
  return [(id<RetainProtocol>)object retain];
}

void objc_release(id object) {
  if (is_block(object))
    _Block_release(object);
  else
    [(id<RetainProtocol>)object release];
}

void objc_storeStrong(id *slot, id object) {
  id old = *slot;
  if (old != object) {
    *slot = objc_retain(object);
    objc_release(old);
  }
}

id objc_retainAutoreleasedReturnValue(id object) {
  return objc_retain(object);
}

id objc_autorelease(id object) {
  if (is_block(object) && object_getClass(object) != (Class)_NSConcreteMallocBlock) return object;
  return [(id<RuntimeAutorelease>)object autorelease];
}
id objc_autoreleaseReturnValue(id object) { return objc_autorelease(object); }
id objc_retainAutorelease(id object) { return objc_autorelease(objc_retain(object)); }
id objc_retainAutoreleaseReturnValue(id object) { return objc_retainAutorelease(object); }
