// SPDX-License-Identifier: Apache-2.0
#include "TestClass.h"
#include <objc/objc.h>

@implementation Test

+ (void)run:(id)str {
  sys_printf("CALLED +[Test run:@%p]\n", str);
}

@end
