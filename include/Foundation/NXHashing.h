// SPDX-License-Identifier: MIT-0
#pragma once
#include <objc/objc.h>
#include "Retain+Protocol.h"

/* Equal keys must have the same hash, stable while they are in a map. */
@protocol NXHashing <RetainProtocol, ObjectProtocol>
- (uintptr_t)hash;
- (id)copy;
@end
