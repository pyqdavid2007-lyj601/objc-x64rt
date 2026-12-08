// SPDX-License-Identifier: MIT-0
#include "unwind.h"
#include <Foundation/Foundation.h>

@interface LifetimeProbe : NXObject
@end

void through_arc(ThrowAction action) {
  __attribute__((objc_precise_lifetime)) LifetimeProbe *probe = [[LifetimeProbe alloc] init];
  action();
}
