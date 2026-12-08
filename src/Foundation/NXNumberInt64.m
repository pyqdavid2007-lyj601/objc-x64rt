// SPDX-License-Identifier: Apache-2.0 AND MIT-0
// Modified by objc-x64rt.
#include "NXNumberInt64.h"
#include <Foundation/Foundation.h>

///////////////////////////////////////////////////////////////////////////////
// LIFECYCLE

@implementation NXNumberInt64

/**
 * @brief Initialize an instance with a int64_t value.
 */
- (id)initWithInt64:(int64_t)value {
  self = [super init];
  if (self) {
    _value = value;
  }
  return self;
}

/**
 * @brief Return an instance with a int64_t value.
 */
+ (NXNumber *)numberWithInt64:(int64_t)value {
  if (value == 0) {
    return [NXNumber zeroValue];
  }
  return [[[NXNumberInt64 alloc] initWithInt64:value] autorelease];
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
  objc_assert(_value >= INT16_MIN && _value <= INT16_MAX);
  return (int16_t)_value;
}

/**
 * @brief Get the stored value as a uint16_t.
 */
- (uint16_t)unsignedInt16Value {
  objc_assert(_value >= 0 && _value <= UINT16_MAX);
  return (uint16_t)_value;
}

/**
 * @brief Get the stored value as a int32_t.
 */
- (int32_t)int32Value {
  objc_assert(_value >= INT32_MIN && _value <= INT32_MAX);
  return (int32_t)_value;
}

/**
 * @brief Returns the 64-bit integer value.
 */
- (int64_t)int64Value {
  return _value;
}

/**
 * @brief Get the stored value as a uint32_t.
 */
- (uint32_t)unsignedInt32Value {
  objc_assert(_value >= 0 && _value <= UINT32_MAX);
  return (uint32_t)_value;
}

/**
 * @brief Returns the 64-bit unsigned integer value.
 */
- (uint64_t)unsignedInt64Value {
  objc_assert(_value >= 0);
  // Ensure the value is non-negative before casting to uint64_t
  return (uint64_t)_value;
}

/**
 * @brief Return the string representation of the value.
 */
- (NXString *)description {
  return [NXString stringWithFormat:@"%ld", _value];
}

/**
 * @brief Returns the appropriate capacity for the JSON representation.
 */
- (size_t)JSONBytes {
  // Format: "-9223372036854775808"
  return 20;
}

@end
