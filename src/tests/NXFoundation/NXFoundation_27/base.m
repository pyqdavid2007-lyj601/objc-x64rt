// SPDX-License-Identifier: MIT-0
#include "base.h"
#include <tests/tests.h>

int load_order, init_order;
SEL value_selector(void) { return @selector(value); }

static long rank(id self OBJC_UNUSED, SEL cmd OBJC_UNUSED) { return 7; }

@implementation DispatchBase
@synthesize value = _value;
+ (BOOL)resolveInstanceMethod:(SEL)selector {
  if (sel_isEqual(selector, @selector(rank)))
    return class_addMethod(self, selector, (IMP)rank, "q@:");
  return [super resolveInstanceMethod:selector];
}
+ (void)load {
  test_assert(self == objc_lookupClass("DispatchBase") && load_order == 0);
  load_order = 1;
}
+ (void)initialize {
  test_assert([self class] == objc_lookupClass("DispatchBase") && init_order == 0);
  init_order = 1;
}
- (void *)pointer { return self; }
- (double)fraction { return 3.25; }
- (long double)extended { return 2.75L; }
- (Pair)pair { return (Pair){1.5, 7}; }
- (Triple)triple:(long)n { return (Triple){n, n + 1, n + 2}; }
@end
