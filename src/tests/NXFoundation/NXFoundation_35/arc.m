// SPDX-License-Identifier: MIT-0
#include <OCFoundation/OCFoundation.h>
#include <tests/tests.h>

void check_imported_objects(void) {
  __weak OCString *observed;
  OCArray *owned;
  @autoreleasepool {
    CFString text = {0};
    test_assert(CFStringAppend(&text, CFStringFromCString("entry")));
    OCString *value = [OCString stringWithCFStringView:CFStringGetView(&text)];
    CFStringDestroy(&text);
    observed = value;
    CFArray source = {0};
    test_assert(CFArrayAppend(&source, (__bridge void *)value));
    owned = [OCArray arrayWithCFArray:&source];
    CFArrayDestroy(&source);
  }
  @autoreleasepool {
    test_assert(observed && owned[0] == observed &&
                CFStringEqual([observed CFStringView], CFStringFromCString("entry")));
    OCArray *copy = [owned copy];
    [owned removeObjectAtIndex:0];
    test_assert(!owned.count && copy.count == 1 && copy[0] == observed);
  }
  test_assert(!observed);
}
