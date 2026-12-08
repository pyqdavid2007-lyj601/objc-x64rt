// SPDX-License-Identifier: Apache-2.0 AND MIT-0
// Modified by objc-x64rt.
#pragma once
#include "api.h"

void __objc_category_detach(Class cls);

/*
 * Registers a category.
 */
void __objc_category_register(struct objc_category *category);

void __objc_category_attach(void);
void __objc_category_load(void);
