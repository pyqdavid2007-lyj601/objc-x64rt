// SPDX-License-Identifier: Apache-2.0 AND MIT-0
// Modified by objc-x64rt.
#include "NXNumberUnsignedInt64.h"
#include <Foundation/Foundation.h>

///////////////////////////////////////////////////////////////////////////////
// LIFECYCLE

@implementation NXNumberUnsignedInt64
- (CFNumber)CFNumberValue { return (CFNumber){CFNumberUnsigned, {.natural = _value}}; }

/**
 * @brief Initialize an instance with a uint64_t value.
 */
- (id)initWithUnsignedInt64:(uint64_t)value {
  self = [super init];
  if (self) {
    _value = value;
  }
  return self;
}

/**
 * @brief Return an instance with a uint64_t value.
 */
+ (NXNumber *)numberWithUnsignedInt64:(uint64_t)value {
  if (value == 0) {
    return [NXNumber zeroValue];
  }
  return
      [[[NXNumberUnsignedInt64 alloc] initWithUnsignedInt64:value] autorelease];
}

/**
 * @brief Get the stored value as a boolean.
 */
- (BOOL)boolValue {
  return _value ? YES : NO;
}

/**
 * @brief Get the stored value as a int16_t.
 */
- (int16_t)int16Value {
  objc_assert(_value <= INT16_MAX);
  return (int16_t)_value;
}

/**
 * @brief Get the stored value as a uint16_t.
 */
- (uint16_t)unsignedInt16Value {
  objc_assert(_value <= UINT16_MAX);
  return (uint16_t)_value;
}

/**
 * @brief Get the stored value as a int32_t.
 */
- (int32_t)int32Value {
  objc_assert(_value <= INT32_MAX);
  return (int32_t)_value;
}

/**
 * @brief Get the stored value as a uint32_t.
 */
- (uint32_t)unsignedInt32Value {
  objc_assert(_value <= UINT32_MAX);
  return (uint32_t)_value;
}

/**
 * @brief Returns the 64-bit integer value.
 */
- (int64_t)int64Value {
  return (int64_t)_value;
}

/**
 * @brief Returns the 64-bit unsigned integer value.
 */
- (uint64_t)unsignedInt64Value {
  return _value;
}

/**
 * @brief Return the string representation of the value.
 */
- (NXString *)description {
  return [NXString stringWithFormat:@"%llu", _value];
}

/**
 * @brief Returns the appropriate capacity for the JSON representation.
 */
- (size_t)JSONBytes {
  // Format: "18446744073709551615"
  return 20; // 20 characters for the maximum value of uint64_t
}

@end
