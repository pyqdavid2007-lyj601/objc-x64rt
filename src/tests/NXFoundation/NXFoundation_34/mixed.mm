// SPDX-License-Identifier: MIT-0
#include <Foundation/Foundation.h>

static unsigned destroyed_errors;
struct MixedError {
    unsigned value;
    ~MixedError() { ++destroyed_errors; }
};
extern "C" unsigned error_destructions() { return destroyed_errors; }
extern "C" void throw_mixed_cpp() { throw MixedError{73}; }

extern "C" void rethrow_any(void (*action)()) {
    try { action(); }
    catch (...) { throw; }
}

extern "C" unsigned interleaved_rethrow(unsigned value, void (*suspend)()) {
    try {
        try { throw MixedError{value}; }
        catch (...) { suspend(); throw; }
    } catch (const MixedError &error) {
        return error.value;
    }
}

extern "C" void through_finally(void (*action)(), unsigned *count) {
    @try { action(); }
    @finally { ++*count; }
}

extern "C" unsigned mixed_catches(void (*action)(), id expected, bool rethrow) {
    try {
        @try {
            action();
        } @catch (NXString *wrong) {
            return 1;
        } @catch (NXNumber *number) {
            if (number != expected) return 2;
            if (rethrow) @throw;
            return 61;
        } @catch (id other) {
            return other == expected ? 42 : 3;
        }
    } catch (const MixedError &error) {
        if (rethrow) throw;
        return error.value;
    }
    return 0;
}
