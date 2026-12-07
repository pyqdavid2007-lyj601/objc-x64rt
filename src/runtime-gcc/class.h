// SPDX-License-Identifier: Apache-2.0 AND MIT-0
// Modified by objc-x64rt.
#pragma once
#include "api.h"
#include <objc/objc.h>

///////////////////////////////////////////////////////////////////////////////////
// TYPES

typedef struct objc_class objc_class_t;

///////////////////////////////////////////////////////////////////////////////////
// METHODS

/*
 * Initializes the Objective-C runtime class table
 */
void __objc_class_init();

/*
 * Register a class in the Objective-C runtime.
 */
void __objc_class_register(objc_class_t *cls);

/*
 * Register a class category in the Objective-C runtime.
 */
void __objc_class_category_register(struct objc_category *cat);

/*
 * Lookup a class by name in the Objective-C runtime.
 * Returns Nil if the class is not found.
 */
Class objc_lookup_class(const char *name);

void __objc_class_resolve_all(void);
void __objc_class_load_all(void);
void __objc_call_load(Class cls, Method method);
Method __objc_find_method(struct objc_method_list *list, const char *name);
