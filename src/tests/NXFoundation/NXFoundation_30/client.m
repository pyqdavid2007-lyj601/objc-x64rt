// SPDX-License-Identifier: MIT-0
#include "ownership.h"
#include <Foundation/Foundation.h>

#if !__has_feature(objc_arc)
#error This translation unit tests compiler-generated ARC ownership.
#endif

static NXObject *held;

void arc_hold(NXObject *object) { held = object; }

NXObject *arc_take(void) {
  NXObject *result = held;
  held = 0;
  return result;
}

int32_t arc_number_value(NXNumber *number) {
  return [number int32Value];
}

NXNumber *arc_make_number(int32_t value) {
  return [NXNumber numberWithInt32:value];
}

ARCReader arc_reader(NXNumber *number) {
  return ^{ return [number int32Value]; };
}

NXObject *arc_identity(NXObject *object) {
  return object;
}

@interface NXNumber (ARCLabel)
- (NSString *)arcLabel;
@end
@implementation NXNumber (ARCLabel)
- (NSString *)arcLabel { return @"ARC"; }
@end

int32_t arc_scoped_value(void) {
  @autoreleasepool {
    NXNumber *number = [NXNumber numberWithInt32:82];
    return [number int32Value] + [[number arcLabel] length];
  }
}
