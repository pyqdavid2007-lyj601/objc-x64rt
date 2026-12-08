// SPDX-License-Identifier: MIT-0
#include <Foundation/Foundation.h>
#include <tests/tests.h>

extern bool check_data(CFData *source);

int main(void) {
  NXZone *zone = [NXZone zoneWithSize:4096];
  size_t baseline = [zone bytesUsed];
  CFData source = {0};
  uint8_t input[] = {1, 2, 3};
  test_assert(CFDataAppendBytes(&source, input, sizeof(input)));
  @autoreleasepool {
    test_assert(check_data(&source));
  }
  test_assert(!source.bytes && !source.length && !source.capacity);
  test_assert([zone bytesUsed] == baseline);
  [zone release];
  return 0;
}
