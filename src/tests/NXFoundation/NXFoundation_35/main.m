// SPDX-License-Identifier: MIT-0
#include <OCFoundation/OCFoundation.h>
#include <tests/tests.h>
#include <string.h>

extern void exercise_members(void);
extern void exercise_runtime(void);
extern int process_records(CFDictionary *records);
extern int check_mrc_properties(void);
extern void check_collection_rollback(void);
extern void check_imported_objects(void);
bool aligned_member(const void *p) { return (uintptr_t)p % 64 == 0; }
static _Thread_local unsigned calls;
unsigned count_local_calls(void) { return ++calls; }

int main(void) {
  NXZone *zone = [NXZone zoneWithSize:8192];
  size_t baseline = [zone bytesUsed];
  @autoreleasepool {
    exercise_members();
    test_assert(check_mrc_properties() == 42);
    check_collection_rollback();
    check_imported_objects();
    exercise_runtime();
    CFDictionary records = {0};
    char key[] = "samples";
    test_assert(CFDictionarySet(&records, CFStringFromCString(key), @[@4, @2, @3]));
    key[0] = 'X';
    test_assert(process_records(&records) == 9);
    CFDictionaryDestroy(&records);
    const char *input = "samples";
    test_assert(strcmp([@(input) UTF8String], input) == 0);
    test_assert(![@0 isEqual:@0.25] && [@2.0 isEqual:@2] && ![@2 isEqual:@2.5]);
    OCError *error = [OCError errorWithDomain:@"records" code:17];
    test_assert(error.code == 17 && strcmp([error.domain UTF8String], "records") == 0);
    sys_date_t epoch = {0};
    OCDate *date = [[[OCDate alloc] initWithSystemDate:&epoch] autorelease];
    OCDate *earlier = [[date copy] autorelease];
    [earlier addTimeInterval:-500000000];
    test_assert(earlier.timeIntervalSince1970 == -0.5 && date.timeIntervalSince1970 == 0);
  }
  test_assert([zone bytesUsed] == baseline);
  [zone release];
  return 0;
}
