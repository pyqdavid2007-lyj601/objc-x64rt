// SPDX-License-Identifier: Apache-2.0 AND MIT-0
// Modified by objc-x64rt.
#include "NXNumberZero.h"
#include <Foundation/Foundation.h>

///////////////////////////////////////////////////////////////////////////////
// TYPES

// Re-usable static instance of NXNumberZero
static NXNumberZero *zeroNumber;

///////////////////////////////////////////////////////////////////////////////
// NXNumberZero

@implementation NXNumberZero

- (void)dealloc {
  if (zeroNumber == self)
    zeroNumber = nil;
  [super dealloc];
}

/**
 * @brief Get a singleton NXNumberZero representing the value zero.
 */
+ (NXNumber *)zeroValue {
  @synchronized(self) {
    if (zeroNumber == nil) {
      objc_assert([NXAutoreleasePool currentPool]);
      zeroNumber = [[[NXNumberZero alloc] init] autorelease];
    }
  }
  return zeroNumber;
}

/**
 * @brief Get the stored value as a boolean.
 */
- (BOOL)boolValue {
  return NO;
}

/**
 * @brief Get the stored value as a 16-bit signed integer.
 */
- (int16_t)int16Value {
  return 0;
}

/**
 * @brief Get the stored value as a 16-bit unsigned integer.
 */
- (uint16_t)unsignedInt16Value {
  return 0;
}

/**
 * @brief Get the stored value as a 32-bit signed integer.
 */
- (int32_t)int32Value {
  return 0;
}

/**
 * @brief Get the stored value as a 32-bit unsigned integer.
 */
- (uint32_t)unsignedInt32Value {
  return 0;
}

/**
 * @brief Get the stored value as a 64-bit signed integer.
 */
- (int64_t)int64Value {
  return 0;
}

/**
 * @brief Get the stored value as a 64-bit unsigned integer.
 */
- (uint64_t)unsignedInt64Value {
  return 0;
}

/**
 * @brief Return the string representation of the value.
 */
- (NXString *)description {
  return [NXString stringWithCString:"0"];
}

/**
 * @brief Returns the appropriate capacity for the JSON representation.
 */
- (size_t)JSONBytes {
  return 1;
}

@end
