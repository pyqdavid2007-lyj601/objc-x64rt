// SPDX-License-Identifier: Apache-2.0 AND MIT-0
// Modified by objc-x64rt.
#include "category.h"
#include "api.h"
#include "class.h"
#include "hash.h"
#include "registry.h"
#include "protocol.h"
#include <objc/objc.h>
#include <runtime-sys/sys.h>

static struct registry categories;

///////////////////////////////////////////////////////////////////////////////

void __objc_category_register(struct objc_category *category) {
  if (category == NULL || category->name == NULL ||
      category->class_name == NULL) {
    return;
  }
#ifdef OBJCDEBUG
  sys_printf("__objc_category_register [%s+%s]\n", category->class_name,
             category->name);
#endif
  registry_each(entry, categories) {
    if (entry->value == category)
      return;
  }
  registry_append(&categories, category, __objc_find_method(category->class_methods, "load"));
  __objc_protocol_list_register(category->protocols);
}

void __objc_category_attach(void) {
  registry_each(entry, categories) {
    struct objc_category *cat = entry->value;
    if (!entry->attached) {
      Class cls = objc_lookup_class(cat->class_name);
      if (!cls)
        continue;
      __objc_index_methods(cls, cat->instance_methods);
      __objc_index_methods(cls->metaclass, cat->class_methods);
      for (struct objc_protocol_list *list = cat->protocols; list; list = list->next)
        for (size_t i = 0; i < list->count; ++i)
          class_addProtocol(cls, list->protocols[i]);
      entry->attached = cls;
    }
  }
}

void __objc_category_load(void) {
  registry_each(entry, categories) {
    if (entry->attached && entry->load && (__objc_flags(entry->attached) & objc_class_flag_loaded)) {
      Method load = entry->load;
      entry->load = NULL;
      __objc_call_load(entry->attached, load);
    }
  }
}

void __objc_category_detach(Class cls) {
  registry_each(entry, categories) {
    if (entry->attached == cls) {
      struct objc_category *category = entry->value;
      entry->attached = Nil;
      entry->load = __objc_find_method(category->class_methods, "load");
    }
  }
}
