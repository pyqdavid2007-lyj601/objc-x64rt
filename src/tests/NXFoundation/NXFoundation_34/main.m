// SPDX-License-Identifier: MIT-0
#include <Foundation/Foundation.h>
#include <tests/tests.h>

extern unsigned mixed_catches(void (*action)(void), id expected, bool rethrow);
extern void throw_mixed_cpp(void);
extern unsigned error_destructions(void);
extern void rethrow_any(void (*action)(void));
extern unsigned interleaved_rethrow(unsigned value, void (*suspend)(void));
extern void through_finally(void (*action)(void), unsigned *count);
extern unsigned __cxa_uncaught_exceptions(void);
static id value;
static unsigned finalized, worker_result;
static void raise_oc(void) { @throw value; }
static void cpp_rethrows_oc(void) { rethrow_any(raise_oc); }
static void rethrow_cpp(void) { mixed_catches(throw_mixed_cpp, nil, true); }
static void cpp_finally(void) { through_finally(throw_mixed_cpp, &finalized); }
static void oc_finally(void) { through_finally(raise_oc, &finalized); }
static void worker(void *argument) {
    (void)argument;
    worker_result = interleaved_rethrow(22, sys_thread_yield);
}

int main(void) {
    NXZone *zone = [NXZone zoneWithSize:4096];
    size_t baseline = [zone bytesUsed];
    @autoreleasepool {
        value = [NXNumber numberWithInt32:61];
        test_assert(mixed_catches(raise_oc, value, false) == 61);
        test_assert(mixed_catches(cpp_rethrows_oc, value, false) == 61);
        test_assert(mixed_catches(rethrow_cpp, nil, false) == 73);
        test_assert(error_destructions() == 1);
        test_assert(mixed_catches(cpp_finally, nil, false) == 73 && finalized == 1);
        test_assert(__cxa_uncaught_exceptions() == 0 && error_destructions() == 2);
        test_assert(mixed_catches(oc_finally, value, false) == 61 && finalized == 2);
        test_assert(__cxa_uncaught_exceptions() == 0);
        @try {
            mixed_catches(raise_oc, value, true);
            test_assert(false);
        } @catch (NXObject *object) {
            test_assert(object == value);
        }
        value = [[[NXObject alloc] init] autorelease];
        test_assert(mixed_catches(raise_oc, value, false) == 42);
    }
    test_assert(sys_thread_create(worker, NULL));
    test_assert(interleaved_rethrow(11, sys_thread_yield) == 11);
    sys_thread_yield();
    test_assert(worker_result == 22 && error_destructions() == 4);
    test_assert([zone bytesUsed] == baseline);
    [zone release];
    return 0;
}
