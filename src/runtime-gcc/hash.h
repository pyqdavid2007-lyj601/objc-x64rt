// SPDX-License-Identifier: Apache-2.0 AND MIT-0
// Modified by objc-x64rt.
#pragma once
#include "class.h"

Method __objc_hash_lookup(Class cls, const char *name);
Method __objc_hash_register(Class cls, Method method, BOOL override);
void __objc_index_methods(Class cls, struct objc_method_list *list);
void __objc_forget_methods(Class cls);
