// SPDX-License-Identifier: Apache-2.0 AND MIT-0
// Modified by objc-x64rt.
#include "api.h"
#include "category.h"
#include "class.h"
#include "protocol.h"
#include "statics.h"
#include <objc/objc.h>
#include <runtime-sys/sys.h>
#include <stdlib.h>

///////////////////////////////////////////////////////////////////////////////

static BOOL has_relative_ivars(struct objc_module *module) {
#if defined(__x86_64__) && defined(__ELF__)
  return module && ((module->version == 9 && module->size == sizeof(*module)) ||
      (module->version == 10 && module->size == sizeof(struct objc_arc_module) &&
       ((struct objc_arc_module *)module)->ownership == 1));
#else
  (void)module;
  return NO;
#endif
}

static void __objc_module_register(struct objc_module *module) {
  BOOL relative = has_relative_ivars(module);
  if (!relative && (!module || module->version != OBJC_ABI_VERSION)) {
    sys_panicf("Invalid abi version: %lu", module ? module->version : 0);
    return;
  }

  struct objc_selector *refs = module->symtab->refs;
  for (; refs && refs->sel_id; ++refs)
    refs->sel_id = sel_registerName(refs->sel_id)->sel_id;

#ifdef OBJCDEBUG
  sys_printf("__objc_module_register %s cls_def_cnt=%d cat_def_cnt=%d\n",
             module->name, module->symtab->cls_def_cnt,
             module->symtab->cat_def_cnt);
#endif

  // Defer processing of classes
  unsigned short j = 0;
  for (unsigned short i = 0; i < module->symtab->cls_def_cnt; i++) {
    objc_class_t *cls = (objc_class_t *)module->symtab->defs[j++];
    if (relative && !(__objc_flags(cls) & objc_class_flag_relative_ivars)) {
      if (cls->metaclass->size < (long)sizeof(*cls) || cls->abi_version != 1 ||
          cls->size > 0 || (cls->ivars && !cls->ivar_offsets)) {
        sys_panicf("Unsupported relative ivar layout: %s", cls->name);
        return;
      }
      cls->info |= objc_class_flag_relative_ivars;
    }
    __objc_class_register(cls);
  }

  // Defer processing of categories
  for (unsigned short i = 0; i < module->symtab->cat_def_cnt; i++) {
    struct objc_category *cat =
        (struct objc_category *)module->symtab->defs[j++];
    __objc_category_register(cat);
  }

  // Defer processing of static instances
  struct objc_static_instances_list **statics = (void *)module->symtab->defs[j];
  while (statics != NULL && *statics != NULL) {
    __objc_statics_register(*(statics++));
  }
}

void __objc_exec_class(struct objc_module *module) {
  objc_sync_enter((id)&__objc_exec_class);
  __objc_module_register(module);
  __objc_class_resolve_all();
  __objc_category_attach();
  if (__objc_statics_load()) {
    __objc_class_load_all();
    __objc_category_load();
  }
  objc_sync_exit((id)&__objc_exec_class);
}

void __objc_force_linking(void) {
  extern void __objc_linking(void);
  __objc_linking();
}
