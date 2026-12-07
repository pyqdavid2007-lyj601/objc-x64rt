// SPDX-License-Identifier: Apache-2.0
#include "Test+Description.h"

@implementation Test (Description)

-(NXConstantString* ) description {
    return self->_value;
}

@end
