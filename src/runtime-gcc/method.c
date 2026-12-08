// SPDX-License-Identifier: MIT-0
#include "class.h"
#include "hash.h"
#include <runtime-sys/sys.h>
#include <string.h>

Method __objc_find_method(struct objc_method_list *list, const char *name) {
  for (; list; list = list->next)
    for (int i = 0; i < list->count; ++i)
      if (strcmp(list->methods[i].name, name) == 0)
        return &list->methods[i];
  return NULL;
}

Method class_getInstanceMethod(Class cls, SEL selector) {
  if (!selector)
    return NULL;
  for (; cls; cls = cls->superclass) {
    Method method = __objc_hash_lookup(cls, sel_getName(selector));
    if (method)
      return method;
  }
  return NULL;
}

Method class_getClassMethod(Class cls, SEL selector) {
  return cls ? class_getInstanceMethod(cls->metaclass, selector) : NULL;
}

SEL method_getName(Method method) {
  return method ? sel_registerName(method->name) : NULL;
}

const char *method_getTypeEncoding(Method method) {
  return method ? method->types : NULL;
}

IMP method_getImplementation(Method method) {
  return method ? __atomic_load_n(&method->imp, __ATOMIC_ACQUIRE) : NULL;
}

static BOOL install_method(Class cls, SEL selector, IMP imp, const char *types,
                           IMP *replaced) {
  if (!cls || !selector || !imp)
    return NO;
  const char *name = sel_getName(selector);
  Method existing = __objc_hash_lookup(cls, name);
  if (!existing) {
    size_t size = types ? strlen(types) + 1 : 1;
    Method method = sys_malloc(sizeof(*method) + size);
    if (!method)
      return NO;
    char *encoding = (char *)(method + 1);
    memcpy(encoding, types ? types : "", size);
    *method = (struct objc_method){.name = sel_getName(sel_registerName(name)),
                                   .types = encoding, .imp = imp};
    existing = __objc_hash_register(cls, method, NO);
    if (existing == method)
      return YES;
    sys_free(method);
  }
  if (existing && replaced)
    *replaced = __atomic_exchange_n(&existing->imp, imp, __ATOMIC_ACQ_REL);
  return NO;
}

BOOL class_addMethod(Class cls, SEL selector, IMP imp, const char *types) {
  return install_method(cls, selector, imp, types, NULL);
}

IMP class_replaceMethod(Class cls, SEL selector, IMP imp, const char *types) {
  IMP old = NULL;
  install_method(cls, selector, imp, types, &old);
  return old;
}

Ivar class_getInstanceVariable(Class cls, const char *name) {
  for (; name && cls; cls = cls->superclass) {
    struct objc_ivar_list *list = cls->ivars;
    for (int i = 0; list && i < list->count; ++i)
      if (strcmp(list->ivars[i].name, name) == 0)
        return &list->ivars[i];
  }
  return NULL;
}

const char *ivar_getName(Ivar ivar) { return ivar ? ivar->name : NULL; }
const char *ivar_getTypeEncoding(Ivar ivar) { return ivar ? ivar->type : NULL; }
ptrdiff_t ivar_getOffset(Ivar ivar) { return ivar ? ivar->offset : 0; }

objc_property_t class_getProperty(Class cls, const char *name) {
  for (; name && cls; cls = cls->superclass) {
    // The versioned Clang class layout extends the original GCC class record.
    Class meta = (__objc_flags(cls) & objc_class_flag_meta) ? cls : cls->metaclass;
    if (meta->size < (long)sizeof(struct objc_class) || cls->abi_version != 1)
      continue;
    for (struct objc_property_list *list = cls->properties; list; list = list->next)
      for (int i = 0; i < list->count; ++i)
        if (strcmp(list->properties[i].name, name) == 0)
          return &list->properties[i];
  }
  return NULL;
}

const char *property_getName(objc_property_t property) {
  return property ? property->name : NULL;
}

IMP method_setImplementation(Method method, IMP imp) {
  return method && imp ? __atomic_exchange_n(&method->imp, imp, __ATOMIC_ACQ_REL) : NULL;
}

void method_exchangeImplementations(Method first, Method second) {
  static char lock;
  if (!first || !second || first == second) return;
  objc_sync_enter((id)&lock);
  IMP old = method_setImplementation(first, method_getImplementation(second));
  method_setImplementation(second, old);
  objc_sync_exit((id)&lock);
}

Ivar *class_copyIvarList(Class cls, unsigned *count) {
  unsigned n = cls && cls->ivars ? (unsigned)cls->ivars->count : 0;
  Ivar *items = n ? sys_malloc(((size_t)n + 1) * sizeof(*items)) : NULL;
  if (items) {
    for (unsigned i = 0; i < n; ++i) items[i] = &cls->ivars->ivars[i];
    items[n] = NULL;
  }
  if (count) *count = items ? n : 0;
  return items;
}

objc_property_t *class_copyPropertyList(Class cls, unsigned *count) {
  Class meta = cls && (__objc_flags(cls) & objc_class_flag_meta) ? cls : object_getClass((id)cls);
  struct objc_property_list *list = meta && meta->size >= (long)sizeof(*cls) &&
                                    cls->abi_version == 1 ? cls->properties : NULL;
  unsigned n = 0;
  for (struct objc_property_list *p = list; p; p = p->next) n += p->count;
  objc_property_t *items = n ? sys_malloc(((size_t)n + 1) * sizeof(*items)) : NULL;
  unsigned i = 0;
  if (items) {
    for (; list; list = list->next)
      for (int j = 0; j < list->count; ++j) items[i++] = &list->properties[j];
    items[i] = NULL;
  }
  if (count) *count = i;
  return items;
}
