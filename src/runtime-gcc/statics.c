// SPDX-License-Identifier: Apache-2.0 AND MIT-0
// Modified by objc-x64rt.
#include "api.h"
#include "class.h"
#include <objc/objc.h>
#include <runtime-sys/sys.h>
#include <string.h>

#define STATICS_TABLE_SIZE 32
static struct objc_static_instances_list *statics_table[STATICS_TABLE_SIZE + 1];

///////////////////////////////////////////////////////////////////////////////

void __objc_statics_init() {
  static BOOL init = NO;
  if (init) {
    return; // Already initialized
  }
  init = YES;
  for (int i = 0; i <= STATICS_TABLE_SIZE; i++) {
    statics_table[i] = NULL;
  }
}

void __objc_statics_register(struct objc_static_instances_list *statics) {
  if (statics == NULL || statics->class_name == NULL) {
    return;
  }
#ifdef OBJCDEBUG
  sys_printf("__objc_statics_register [%s]\n", statics->class_name);
#endif
  for (int i = 0; i < STATICS_TABLE_SIZE; i++) {
    if (statics_table[i] == statics) {
      // Static list is already registered, nothing to do
      return;
    }
    if (statics_table[i] == NULL) {
      // Found empty slot, register the static list
      statics_table[i] = statics;
      return;
    }
  }
  sys_panicf("Static instances table is full, cannot register class: %s",
             statics->class_name);
}

BOOL __objc_statics_load() {
  BOOL ready = YES;
  for (int i = 0; i < STATICS_TABLE_SIZE; i++) {
    struct objc_static_instances_list *list = statics_table[i];
    if (list == NULL) {
      continue; // No static instances in this slot
    }
    Class cls = objc_lookup_class(list->class_name);
    if (!cls) {
      ready = NO;
      continue;
    }
    for (id *instance = list->instances; *instance; ++instance)
      (*instance)->isa = cls;
    statics_table[i] = NULL;
  }

  return ready;
}
