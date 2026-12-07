// SPDX-License-Identifier: MIT-0
#include "exception.h"
#include <tests/tests.h>

static unsigned destroyed;
static NXAutoreleasePool *inner;
@implementation UnwindProbe
- (void)dealloc {
  ++destroyed;
  [super dealloc];
}
@end

void mrc_throw(id error) {
  @throw error;
}

void retain_inner_pool(void) {
  inner = [[NXAutoreleasePool currentPool] retain];
}

int main(void) {
  NXZone *zone = [NXZone zoneWithSize:4096];
  NXAutoreleasePool *parent = [[NXAutoreleasePool alloc] init];
  size_t baseline = [zone bytesUsed];
  @autoreleasepool {
    NXNumber *number = [NXNumber numberWithInt32:4711];
    unsigned stage = 0;
    @try {
      @try {
        arc_unwind(number);
        test_assert(false);
      } @catch (NXString *unrelated) {
        test_assert(false);
      } @catch (NXNumber *caught) {
        test_assert(caught == number && [caught int32Value] == 4711);
        test_assert(destroyed == 1);
        stage = 1;
        @throw;
      } @finally {
        test_assert(stage == 1);
        stage = 2;
      }
    } @catch (id caught) {
      test_assert(caught == number && stage == 2);
      stage = 3;
    }
    test_assert(stage == 3);

    @try {
      @try {
        @autoreleasepool {
          arc_throw_probe();
        }
        test_assert(false);
      } @finally {
        ++stage;
      }
    } @catch (UnwindProbe *caught) {
      test_assert([caught class] == [UnwindProbe class] && destroyed == 1);
      ++stage;
    }
    test_assert(stage == 5);
  }
  test_assert(destroyed == 2 && [NXAutoreleasePool currentPool] == parent);
  [inner release];
  test_assert([NXAutoreleasePool currentPool] == parent && [zone bytesUsed] == baseline);
  [parent release];
  [zone release];
  return 0;
}
