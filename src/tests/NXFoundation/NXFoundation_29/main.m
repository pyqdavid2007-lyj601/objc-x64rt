// SPDX-License-Identifier: MIT-0
#include <Foundation/Foundation.h>
#include <tests/tests.h>

int main(void) {
  NXZone *zone = [NXZone zoneWithSize:8192];
  @autoreleasepool {
    NXNumber *first = @41;
    NXNumber *second = @42;
    NXArray *array = @[first];
    size_t index = 0;
    test_assert(array[index] == first);
    array[index++] = second;
    test_assert(index == 1 && [array objectAtIndex:0] == second);
    array[index] = first;
    test_assert([array count] == 2 && array[index] == first);

    NXString *key = [NXString stringWithFormat:@"item%u", 1u];
    NXMap *map = @{};
    map[key] = first;
    test_assert([map objectForKey:key] == first && map[key] == first);
    map[key] = second;
    test_assert([map count] == 1 && map[key] == second);
    map[key] = nil;
    test_assert([map count] == 0 && map[key] == nil);
  }
  [zone release];
  return 0;
}
