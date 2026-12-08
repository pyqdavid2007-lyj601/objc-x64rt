// SPDX-License-Identifier: MIT-0
#include "unwind.h"
#include <Foundation/Foundation.h>
#include <tests/tests.h>

static unsigned destroyed, cpp_destroyed;
static NXNumber *expected;
@interface LifetimeProbe : NXObject
@end
@implementation LifetimeProbe
- (void)dealloc {
  ++destroyed;
  [super dealloc];
}
@end

void through_mrc(ThrowAction action) {
  @try { through_arc(action); }
  @catch (NXString *unexpected) { test_assert(false); }
}

static void raise_oc(void) { @throw expected; }
static void cpp_from_mrc(void) { through_mrc(raise_cpp); }
static void oc_from_cpp(void) { through_cpp(raise_oc, &cpp_destroyed); }

int main(void) {
  NXZone *zone = [NXZone zoneWithSize:4096];
  size_t baseline = [zone bytesUsed];
  @autoreleasepool {
    expected = [NXNumber numberWithInt32:61];
    test_assert(catch_cpp(cpp_from_mrc) == 73 && destroyed == 1);
    @try {
      through_arc(oc_from_cpp);
      test_assert(false);
    } @catch (NXNumber *caught) {
      test_assert(caught == expected && [caught int32Value] == 61);
      test_assert(cpp_destroyed == 1 && destroyed == 2);
    }
  }
  test_assert([zone bytesUsed] == baseline);
  [zone release];
  return 0;
}
