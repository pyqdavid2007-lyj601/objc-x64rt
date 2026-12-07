// SPDX-License-Identifier: Apache-2.0 AND MIT-0
// Modified by objc-x64rt.
#include <Foundation/Foundation.h>

///////////////////////////////////////////////////////////////////////////////
// TYPES

// Re-usable static instance of NXNull
static NXNull *nullValue;

///////////////////////////////////////////////////////////////////////////////
// LIFECYCLE

@implementation NXNull

- (void)dealloc {
  if (nullValue == self)
    nullValue = nil;
  [super dealloc];
}

+ (NXNull *)nullValue {
  @synchronized(self) {
    if (nullValue == nil) {
      objc_assert([NXAutoreleasePool currentPool]);
      nullValue = [[[NXNull alloc] init] autorelease];
    }
  }
  return nullValue;
}

/**
 * @brief Return the string representation of a null value.
 */
- (NXString *)description {
  return [NXString stringWithCString:"null"];
}

/**
 * @brief Return the JSON string representation of a null value.
 */
- (NXString *)JSONString {
  return [self description];
}

/**
 * @brief Returns the appropriate capacity for the JSON representation.
 */
- (size_t)JSONBytes {
  return 4;
}

@end
