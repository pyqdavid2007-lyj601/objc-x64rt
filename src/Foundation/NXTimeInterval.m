// SPDX-License-Identifier: Apache-2.0 AND MIT-0
// Modified by objc-x64rt.
#include <Foundation/Foundation.h>
#include <stdint.h>

///////////////////////////////////////////////////////////////////////////////
// TYPES

/** @brief Base unit: 1 nanosecond */
const NXTimeInterval Nanosecond = 1;

/** @brief 1 millisecond = 1,000,000 nanoseconds */
const NXTimeInterval Millisecond = 1000000 * Nanosecond;

/** @brief 1 second = 1000 milliseconds */
const NXTimeInterval Second = 1000 * Millisecond;

/** @brief 1 minute = 60 seconds */
const NXTimeInterval Minute = 60 * Second;

/** @brief 1 hour = 60 minutes */
const NXTimeInterval Hour = 60 * Minute;

/** @brief 1 day = 24 hours */
const NXTimeInterval Day = 24 * Hour;

///////////////////////////////////////////////////////////////////////////////
// PUBLIC METHODS

/**
 * @brief Converts a time interval to milliseconds.
 */
int32_t NXTimeIntervalMilliseconds(NXTimeInterval interval) {
  // Convert nanoseconds to milliseconds
  int64_t ms = interval / Millisecond;

  // Clamp to int32_t range to prevent overflow
  if (ms > INT32_MAX) {
    return INT32_MAX;
  } else if (ms < INT32_MIN) {
    return INT32_MIN;
  }
  return (int32_t)ms;
}

/**
 * @brief Converts a time interval to a string representation.
 */
NXString *NXTimeIntervalDescription(NXTimeInterval interval,
                                    NXTimeInterval truncate) {

  // Handle negative intervals by taking absolute value and adding minus sign
  BOOL isNegative = interval < 0;
  uint64_t remaining = isNegative ? -(uint64_t)interval : (uint64_t)interval;

  // Truncate the interval to the specified precision
  if (truncate > 0) {
    remaining -= remaining % truncate;
  }
  if (remaining == 0) {
    return [NXString stringWithCString:"0s"];
  }

  // Create a string with capacity for the maximum possible length
  NXString *desc = [NXString stringWithCapacity:64];

  // Add minus sign for negative intervals
  if (isNegative) {
    [desc appendCString:"-"];
  }

  // Calculate each time component
  long days = remaining / Day;
  remaining %= Day;
  if (days > 0) {
    [desc appendStringWithFormat:@"%ld day%s ", days, (days == 1) ? "" : "s"];
  }

  long hours = remaining / Hour;
  remaining %= Hour;
  if (hours > 0) {
    [desc appendStringWithFormat:@"%ldh ", hours];
  }

  long minutes = remaining / Minute;
  remaining %= Minute;
  if (minutes > 0) {
    [desc appendStringWithFormat:@"%ldm ", minutes];
  }

  long seconds = remaining / Second;
  remaining %= Second;
  if (seconds > 0) {
    [desc appendStringWithFormat:@"%lds ", seconds];
  }

  long milliseconds = remaining / Millisecond;
  if (milliseconds > 0) {
    [desc appendStringWithFormat:@"%ldms ", milliseconds];
  }

  // Return the formatted string, trimming any trailing spaces
  [desc trimWhitespace];
  return desc;
}

/**
 * @brief Get the time interval since the application started.
 */
NXTimeInterval NXTimeIntervalTimestamp(void) {
  return sys_date_get_timestamp() * Millisecond;
}
