// SPDX-License-Identifier: Apache-2.0 AND MIT-0
// Modified by objc-x64rt.
#include "category.h"
#include "api.h"
#include "class.h"
#include "hash.h"
#include <objc/objc.h>
#include <runtime-sys/sys.h>

#define CATEGORY_TABLE_SIZE 32
static struct objc_category *category_table[CATEGORY_TABLE_SIZE + 1];
static Class attached[CATEGORY_TABLE_SIZE];
static Method pending_load[CATEGORY_TABLE_SIZE];

///////////////////////////////////////////////////////////////////////////////

void __objc_category_init() {
  static BOOL init = NO;
  if (init) {
    return; // Already initialized
  }
  init = YES;
  for (int i = 0; i <= CATEGORY_TABLE_SIZE; i++) {
    category_table[i] = NULL;
  }
}

void __objc_category_register(struct objc_category *category) {
  if (category == NULL || category->name == NULL ||
      category->class_name == NULL) {
    return;
  }
#ifdef OBJCDEBUG
  sys_printf("__objc_category_register [%s+%s]\n", category->class_name,
             category->name);
#endif
  for (int i = 0; i < CATEGORY_TABLE_SIZE; i++) {
    if (category_table[i] == category) {
      // Category is already registered, nothing to do
      return;
    }
    if (category_table[i] == NULL) {
      // Found empty slot, register the category
      category_table[i] = category;
      return;
    }
  }
  sys_panicf("Category table is full, cannot register category: %s",
             category->name);
}

void __objc_category_attach(void) {
  for (int i = 0; category_table[i]; ++i) {
    struct objc_category *cat = category_table[i];
    if (!attached[i]) {
      Class cls = objc_lookup_class(cat->class_name);
      if (!cls)
        continue;
      pending_load[i] = __objc_find_method(cat->class_methods, "load");
      __objc_index_methods(cls, cat->instance_methods);
      __objc_index_methods(cls->metaclass, cat->class_methods);
      attached[i] = cls;
    }
  }
}

void __objc_category_load(void) {
  for (int i = 0; category_table[i]; ++i) {
    if (pending_load[i] && (__objc_flags(attached[i]) & objc_class_flag_loaded)) {
      Method load = pending_load[i];
      pending_load[i] = NULL;
      __objc_call_load(attached[i], load);
    }
  }
}
