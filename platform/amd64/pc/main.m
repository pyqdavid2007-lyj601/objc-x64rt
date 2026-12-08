// SPDX-License-Identifier: MIT-0
#include <OCFoundation/OCFoundation.h>

int main(void) {
    NXZone *zone = [NXZone zoneWithSize:4096];
    @autoreleasepool {
        OCString *message = [OCString stringWithUTF8String:"Objective-C on AMD64"];
        sys_printf("%s\n", [message UTF8String]);
    }
    [zone release];
    return 0;
}
