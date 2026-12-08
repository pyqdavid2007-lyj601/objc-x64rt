// SPDX-License-Identifier: MIT-0
#pragma once
#include <objc/runtime.h>

id objc_retain(id object);
void objc_release(id object);
id objc_autorelease(id object);
id objc_retainAutorelease(id object);
