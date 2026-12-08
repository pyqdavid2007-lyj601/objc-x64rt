// SPDX-License-Identifier: Apache-2.0 AND MIT-0
// Modified by objc-x64rt.
#include "NXNumberBool.h"
#include "NXNumberInt16.h"
#include "NXNumberInt32.h"
#include "NXNumberInt64.h"
#include "NXNumberUnsignedInt16.h"
#include "NXNumberUnsignedInt32.h"
#include "NXNumberUnsignedInt64.h"
#include "NXNumberZero.h"
#include <Foundation/Foundation.h>
#include <runtime-sys/sys.h>
#include <stdio.h>
#include <string.h>

@interface NXNumberDouble : NXNumber {
@public
  double value;
}
@end

@implementation NXNumberDouble
- (CFNumber)CFNumberValue { return (CFNumber){CFNumberFloating, {.real = value}}; }
- (BOOL)boolValue { return value != 0; }
- (int64_t)int64Value { objc_assert(value >= -0x1p63 && value < 0x1p63); return (int64_t)value; }
- (uint64_t)unsignedInt64Value { objc_assert(value >= 0 && value < 0x1p64); return (uint64_t)value; }
- (int32_t)int32Value { return (int32_t)[self int64Value]; }
- (int16_t)int16Value { return (int16_t)[self int64Value]; }
- (uint32_t)unsignedInt32Value { return (uint32_t)[self unsignedInt64Value]; }
- (uint16_t)unsignedInt16Value { return (uint16_t)[self unsignedInt64Value]; }
- (NXString *)description {
  char buffer[32];
  snprintf(buffer, sizeof(buffer), "%.17g", value);
  return [NXString stringWithUTF8String:buffer];
}
- (NXString *)JSONString { return __builtin_isfinite(value) ? [self description] : [NXString stringWithCString:"null"]; }
- (size_t)JSONBytes { return 32; }
@end

///////////////////////////////////////////////////////////////////////////////
// PUBLIC METHODS

/**
 * @brief Generate a random 32-bit signed integer.
 */
int32_t NXRandInt32() { return (int32_t)sys_random_uint32(); }

/**
 * @brief Generate a random 32-bit unsigned integer.
 */
uint32_t NXRandUnsignedInt32() { return sys_random_uint32(); }

///////////////////////////////////////////////////////////////////////////////
// NXNumber

@implementation NXNumber

+ (NXNumber *)numberWithDouble:(double)value {
  NXNumberDouble *number = [[NXNumberDouble alloc] init];
  if (number) number->value = value;
  return [number autorelease];
}
+ (NXNumber *)numberWithFloat:(float)value { return [self numberWithDouble:value]; }
- (CFNumber)CFNumberValue { return (CFNumber){CFNumberSigned, {.integer = [self int64Value]}}; }
- (double)doubleValue { return CFNumberGetDouble([self CFNumberValue]); }
- (float)floatValue { return (float)[self doubleValue]; }
- (id)copy { return [self retain]; }
- (uintptr_t)hash {
  double value = [self doubleValue];
  uint64_t bits;
  if (value == 0) return 0;
  memcpy(&bits, &value, sizeof(bits));
  return (uintptr_t)(bits ^ (bits >> 32));
}
- (BOOL)isEqual:(id)object {
  return self == object || (object_isKindOfClass(object, [NXNumber class]) &&
                            CFNumberEqual([self CFNumberValue], [(NXNumber *)object CFNumberValue]));
}

+ (NXNumber *)numberWithChar:(signed char)value { return [self numberWithInt16:value]; }
+ (NXNumber *)numberWithUnsignedChar:(unsigned char)value { return [self numberWithUnsignedInt16:value]; }
+ (NXNumber *)numberWithShort:(short)value { return [self numberWithInt16:value]; }
+ (NXNumber *)numberWithUnsignedShort:(unsigned short)value { return [self numberWithUnsignedInt16:value]; }
+ (NXNumber *)numberWithInt:(int)value { return [self numberWithInt32:value]; }
+ (NXNumber *)numberWithUnsignedInt:(unsigned int)value { return [self numberWithUnsignedInt32:value]; }
+ (NXNumber *)numberWithLong:(long)value { return [self numberWithInt64:value]; }
+ (NXNumber *)numberWithUnsignedLong:(unsigned long)value { return [self numberWithUnsignedInt64:value]; }
+ (NXNumber *)numberWithLongLong:(long long)value { return [self numberWithInt64:value]; }
+ (NXNumber *)numberWithUnsignedLongLong:(unsigned long long)value { return [self numberWithUnsignedInt64:value]; }

/**
 * @brief Create an NXNumber object with a boolean value.
 */
+ (NXNumber *)numberWithBool:(BOOL)value {
  return value ? [NXNumberBool trueValue] : [NXNumberBool falseValue];
}

/**
 * @brief Create an NXNumber object with a 16-bit signed integer value.
 */
+ (NXNumber *)numberWithInt16:(int16_t)value {
  return [NXNumberInt16 numberWithInt16:value];
}

/**
 * @brief Create an NXNumber object with a 16-bit unsigned integer value.
 */
+ (NXNumber *)numberWithUnsignedInt16:(uint16_t)value {
  return [NXNumberUnsignedInt16 numberWithUnsignedInt16:value];
}

/**
 * @brief Create an NXNumber object with a 32-bit signed integer value.
 */
+ (NXNumber *)numberWithInt32:(int32_t)value {
  return [NXNumberInt32 numberWithInt32:value];
}

/**
 * @brief Create an NXNumber object with a 32-bit unsigned integer value.
 */
+ (NXNumber *)numberWithUnsignedInt32:(uint32_t)value {
  return [NXNumberUnsignedInt32 numberWithUnsignedInt32:value];
}

/**
 * @brief Create an NXNumber object with a 64-bit signed integer value.
 */
+ (NXNumber *)numberWithInt64:(int64_t)value {
  return [NXNumberInt64 numberWithInt64:value];
}

/**
 * @brief Create an NXNumber object with a 64-bit unsigned integer value.
 */
+ (NXNumber *)numberWithUnsignedInt64:(uint64_t)value {
  return [NXNumberUnsignedInt64 numberWithUnsignedInt64:value];
}

/**
 * @brief Get a singleton NXNumber representing the boolean value true.
 */
+ (NXNumber *)trueValue {
  return [NXNumberBool trueValue];
}

/**
 * @brief Get a singleton NXNumber representing the boolean value false.
 */
+ (NXNumber *)falseValue {
  return [NXNumberBool falseValue];
}

/**
 * @brief Get a singleton NXNumber representing a zero value.
 */
+ (NXNumber *)zeroValue {
  return [NXNumberZero zeroValue];
}

/**
 * @brief Get the stored value as a boolean.
 * @note Default implementation returns NO.
 */
- (BOOL)boolValue {
  return NO;
}

/**
 * @brief Get the stored value as a 16-bit signed integer.
 * @note Default implementation returns 0 as it's always subclassed.
 */
- (int16_t)int16Value {
  return 0;
}

/**
 * @brief Get the stored value as a 16-bit unsigned integer.
 * @note Default implementation returns 0 as it's always subclassed.
 */
- (uint16_t)unsignedInt16Value {
  return 0;
}

/**
 * @brief Get the stored value as a 32-bit signed integer.
 * @note Default implementation returns 0 as it's always subclassed.
 */
- (int32_t)int32Value {
  return 0;
}

/**
 * @brief Get the stored value as a 32-bit unsigned integer.
 * @note Default implementation returns 0 as it's always subclassed.
 */
- (uint32_t)unsignedInt32Value {
  return 0;
}

/**
 * @brief Get the stored value as a 64-bit signed integer.
 * @note Default implementation returns 0 as it's always subclassed.
 */
- (int64_t)int64Value {
  return 0;
}

/**
 * @brief Get the stored value as a 64-bit unsigned integer.
 * @note Default implementation returns 0 as it's always subclassed.
 */
- (uint64_t)unsignedInt64Value {
  return 0;
}

/**
 * @brief Return the JSON string representation of a number value.
 */
- (NXString *)JSONString {
  return [self description];
}

/**
 * @brief Returns the appropriate capacity for the JSON representation.
 * @note Default implementation returns 0 as it's always subclassed.
 */
- (size_t)JSONBytes {
  return 0;
}

@end
