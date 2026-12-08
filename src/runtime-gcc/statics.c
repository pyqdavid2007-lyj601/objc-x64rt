// SPDX-License-Identifier: Apache-2.0 AND MIT-0
// Modified by objc-x64rt.
#include "api.h"
#include "class.h"
#include "registry.h"
#include <objc/objc.h>
#include <runtime-sys/sys.h>
#include <string.h>

static struct registry pending;

///////////////////////////////////////////////////////////////////////////////

void __objc_statics_register(struct objc_static_instances_list *statics) {
  if (statics == NULL || statics->class_name == NULL) {
    return;
  }
#ifdef OBJCDEBUG
  sys_printf("__objc_statics_register [%s]\n", statics->class_name);
#endif
  registry_each(entry, pending) {
    if (entry->value == statics)
      return;
  }
  registry_append(&pending, statics, NULL);
}

BOOL __objc_statics_load() {
  BOOL ready = YES;
  struct registration **link = &pending.first;
  pending.last = NULL;
  while (*link) {
    struct registration *entry = *link;
    struct objc_static_instances_list *list = entry->value;
    Class cls = objc_lookup_class(list->class_name);
    if (!cls) {
      ready = NO;
      pending.last = entry;
      link = &entry->next;
      continue;
    }
    for (id *instance = list->instances; *instance; ++instance)
      (*instance)->isa = cls;
    *link = entry->next;
    sys_free(entry);
  }

  return ready;
}
