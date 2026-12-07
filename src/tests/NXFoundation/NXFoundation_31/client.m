// SPDX-License-Identifier: MIT-0
#include "exception.h"

#if !__has_feature(objc_arc)
#error This test needs ARC exception cleanups.
#endif

void arc_unwind(NXNumber *error) {
  __attribute__((objc_precise_lifetime)) UnwindProbe *probe = [[UnwindProbe alloc] init];
  mrc_throw(error);
  (void)probe;
}

void arc_throw_probe(void) {
  @autoreleasepool {
    retain_inner_pool();
    @throw [[UnwindProbe alloc] init];
  }
}
