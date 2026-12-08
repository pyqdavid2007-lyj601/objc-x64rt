// SPDX-License-Identifier: MIT-0
#pragma once
#include <objc/runtime.h>

id __objc_construct_instance(id object, void *context, void (*free_storage)(void *, id));
void __objc_destruct_from(id object, Class cls);
size_t __objc_instance_alignment(Class cls);
