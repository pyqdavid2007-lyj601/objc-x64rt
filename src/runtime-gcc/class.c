// SPDX-License-Identifier: Apache-2.0 AND MIT-0
// Modified by objc-x64rt.
#include "class.h"
#include "api.h"
#include "hash.h"
#include "protocol.h"
#include "registry.h"
#include "category.h"
#include "lifecycle.h"
#include <objc/objc.h>
#include <runtime-sys/sys.h>
#include <string.h>
#include <limits.h>
#include <stdlib.h>

static struct registry classes;

///////////////////////////////////////////////////////////////////////////////

void __objc_class_register(objc_class_t *p) {
  if (p == NULL || p->name == NULL) {
    return;
  }
#ifdef OBJCDEBUG
  sys_printf("__objc_class_register %c[%s] @%p size=%ld\n",
             p->info & objc_class_flag_meta ? '+' : '-', p->name, p, p->size);
#endif
  registry_each(entry, classes) {
    Class cls = entry->value;
    if (cls == p)
      return;
    if (strcmp(cls->name, p->name) == 0) {
      sys_panicf("Duplicate class named: %s", p->name);
      return;
    }
  }
  objc_sync_enter((id)&classes);
  registry_append(&classes, p, __objc_find_method(p->metaclass->methods, "load"));
  objc_sync_exit((id)&classes);
  __objc_protocol_list_register(p->protocols);
}

/**
 * Lookup the class in the class table by name.
 * Returns the class, or Nil if not found.
 */
static Class lookup_named_class(const char *name, BOOL resolved_only) {
  if (name == NULL) {
    return Nil;
  }
  objc_sync_enter((id)&classes);
  Class result = Nil;
  registry_each(entry, classes) {
    Class cls = entry->value;
    if (strcmp(cls->name, name) == 0) {
      if (!resolved_only || (__objc_flags(cls) & objc_class_flag_resolved)) result = cls;
      break;
    }
  }
  objc_sync_exit((id)&classes);
  return result;
}

objc_class_t *__objc_lookup_class(const char *name) {
  return lookup_named_class(name, NO);
}

Class objc_lookup_class(const char *name) {
  return lookup_named_class(name, YES);
}

static void resolve_relative_ivars(Class cls, Class parent) {
  long base = parent ? parent->size : 0;
  cls->size = base - cls->size;
  int **offsets = cls->ivar_offsets;
  struct objc_ivar_list *list = cls->ivars;
  for (int i = 0; list && i < list->count; ++i) {
    // A relative offset can be negative when a subclass uses its parent's tail padding.
    list->ivars[i].offset += base;
    *offsets[i] = list->ivars[i].offset;
  }
}

void __objc_class_resolve_all(void) {
  BOOL progress;
  do {
    progress = NO;
    registry_each(entry, classes) {
      Class cls = entry->value;
      if (__objc_flags(cls) & objc_class_flag_resolved)
        continue;
      Class parent = objc_lookup_class((const char *)cls->superclass);
      if (cls->superclass && !parent)
        continue;
      if (__objc_flags(cls) & objc_class_flag_relative_ivars)
        resolve_relative_ivars(cls, parent);
      cls->superclass = parent;
      Class meta = cls->metaclass;
      meta->superclass = parent ? parent->metaclass : Nil;
      meta->metaclass = parent ? parent->metaclass->metaclass : meta;
      __objc_index_methods(cls, cls->methods);
      __objc_index_methods(meta, meta->methods);
      __atomic_fetch_or(&cls->info, objc_class_flag_resolved, __ATOMIC_RELEASE);
      progress = YES;
    }
  } while (progress);
}

void __objc_call_load(Class cls, Method method) {
  if (method) {
    void (*load)(id, SEL) = (void (*)(id, SEL))method_getImplementation(method);
    load((id)cls, sel_registerName("load"));
  }
}

void __objc_class_load_all(void) {
  BOOL progress;
  do {
    progress = NO;
    registry_each(entry, classes) {
      Class cls = entry->value;
      if (!(__objc_flags(cls) & objc_class_flag_resolved) ||
          (__objc_flags(cls) & objc_class_flag_loaded))
        continue;
      if (cls->superclass && !(__objc_flags(cls->superclass) & objc_class_flag_loaded))
        continue;
      __atomic_fetch_or(&cls->info, objc_class_flag_loaded, __ATOMIC_RELEASE);
      __objc_call_load(cls, entry->load);
      progress = YES;
    }
  } while (progress);
}

///////////////////////////////////////////////////////////////////////////////

/**
 * Class lookup function. Panics if the class is not found.
 */
Class objc_get_class(const char *name) {
  Class cls = objc_lookup_class(name);
  if (cls == Nil) {
    sys_panicf("objc_get_class: class %s not found", name);
    return Nil;
  }
  return cls;
}

/**
 * Looks up the class with the specified name. Returns Nil if the class is not
 * found.
 */
Class objc_lookupClass(const char *name) {
  return name ? objc_lookup_class(name) : Nil;
}

/**
 * Returns the name of the class, or NULL if the class is Nil.
 */
const char *class_getName(Class cls) { return cls ? cls->name : NULL; }

/**
 * Returns the name of the class of the object, or NULL if the object is nil.
 */
const char *object_getClassName(id obj) { return obj ? obj->isa->name : NULL; }

/**
 * Returns the class of the object. Returns Nil if the object is nil.
 */
Class object_getClass(id object) { return object ? object->isa : Nil; }

void __objc_destruct_from(id object, Class cls) {
  for (; cls; cls = cls->superclass) {
    // Each .cxx_destruct cleans only the ivars declared by its own class.
    Method method = __objc_hash_lookup(cls, ".cxx_destruct");
    if (method) {
      void (*destroy)(id, SEL) = (void (*)(id, SEL))method_getImplementation(method);
      destroy(object, method_getName(method));
    }
  }
}

void *objc_destructInstance(id object) {
  __objc_destruct_from(object, object_getClass(object));
  objc_removeAssociatedObjects(object);
  return object;
}

/**
 * Sets the class of the object to the specified class.
 */
void object_setClass(id object, Class cls) {
  if (object == NULL || cls == NULL) {
    sys_panicf("object_setClass: object or class is NULL");
    return;
  }
  if (__objc_flags(cls) & objc_class_flag_meta) {
    sys_panicf("object_setClass: cannot set class to a metaclass");
    return;
  }
  object->isa = cls; // Set the class of the object
}

/**
 * Checks if an instance class matches, or subclass of another class.
 */
BOOL object_isKindOfClass(id object, Class cls) {
  if (object == nil) {
    return NO;
  }
  if (cls == Nil) {
    sys_panicf("object_isKindOfClass: class is Nil");
    return NO;
  }
  Class objClass = object->isa; // Get the class of the object
  while (objClass != Nil) {
    if (objClass == cls) {
      return YES; // Found a match
    }
    objClass = objClass->superclass; // Move up the superclass chain
  }
  return NO; // No match found
}

/**
 * Returns the size of an instance of the named class, in bytes. Returns 0 if
 * the class is Nil
 */
size_t class_getInstanceSize(Class cls) { return cls ? cls->size : 0; }

/**
 * Returns the superclass of an instance, or Nil if it is a root class
 */
Class object_getSuperclass(id obj) { return obj ? obj->isa->superclass : Nil; }

/**
 * Returns the superclass of a class, or Nil if it is a root class
 */
Class class_getSuperclass(Class cls) { return cls ? cls->superclass : Nil; }

Class *objc_copyClassList(unsigned *count) {
  objc_sync_enter((id)&classes);
  unsigned n = 0;
  registry_each(entry, classes) ++n;
  Class *result = sys_malloc(((size_t)n + 1) * sizeof(Class));
  unsigned i = 0;
  if (result) {
    registry_each(entry, classes) {
      if (__objc_flags((Class)entry->value) & objc_class_flag_resolved) result[i++] = entry->value;
    }
    result[i] = Nil;
  }
  objc_sync_exit((id)&classes);
  if (count) *count = i;
  return result;
}

Class objc_allocateClassPair(Class parent, const char *name, size_t extra) {
  if (!name || !*name || __objc_lookup_class(name) ||
      (parent && !(__objc_flags(parent) & objc_class_flag_resolved)) ||
      extra > SIZE_MAX - sizeof(struct objc_class)) return Nil;
  Class cls = sys_malloc(sizeof(*cls) + extra);
  Class meta = sys_malloc(sizeof(*meta) + extra);
  if (!cls || !meta) { sys_free(cls); sys_free(meta); return Nil; }
  memset(cls, 0, sizeof(*cls) + extra);
  memset(meta, 0, sizeof(*meta) + extra);
  cls->name = meta->name = sel_getName(sel_registerName(name));
  cls->superclass = parent;
  cls->metaclass = meta;
  cls->size = parent ? parent->size : (long)sizeof(struct objc_object);
  cls->info = objc_class_flag_dynamic;
  cls->abi_version = meta->abi_version = 1;
  meta->info = objc_class_flag_meta | objc_class_flag_dynamic;
  meta->metaclass = parent ? parent->metaclass->metaclass : meta;
  meta->superclass = parent ? parent->metaclass : Nil;
  meta->size = sizeof(*meta);
  return cls;
}

BOOL class_addIvar(Class cls, const char *name, size_t size, uint8_t log_alignment, const char *types) {
  if (!cls || !name || !types || !size || log_alignment >= sizeof(size_t) * CHAR_BIT ||
      !(__objc_flags(cls) & objc_class_flag_dynamic) ||
      (__objc_flags(cls) & (objc_class_flag_resolved | objc_class_flag_meta)) ||
      class_getInstanceVariable(cls, name)) return NO;
  size_t alignment = (size_t)1 << log_alignment;
  size_t offset = ((size_t)cls->size + alignment - 1) & ~(alignment - 1);
  if (offset > INT_MAX || size > INT_MAX - offset) return NO;
  int n = cls->ivars ? cls->ivars->count : 0;
  size_t bytes = offsetof(struct objc_ivar_list, ivars) + (size_t)n * sizeof(struct objc_ivar);
  struct objc_ivar_list *list = sys_malloc(bytes + sizeof(struct objc_ivar));
  if (!list) return NO;
  if (n) memcpy(list, cls->ivars, bytes);
  list->ivars[n] = (struct objc_ivar){sel_getName(sel_registerName(name)),
                                      sel_getName(sel_registerName(types)), (int)offset};
  list->count = n + 1;
  sys_free(cls->ivars);
  cls->ivars = list;
  cls->size = (long)(offset + size);
  if (alignment > (uintptr_t)cls->extra_data) cls->extra_data = (void *)alignment;
  return YES;
}

void objc_registerClassPair(Class cls) {
  if (!cls || !(__objc_flags(cls) & objc_class_flag_dynamic)) return;
  objc_sync_enter((id)&__objc_exec_class);
  if (!__objc_lookup_class(cls->name)) {
    cls->info |= objc_class_flag_resolved | objc_class_flag_loaded;
    cls->metaclass->info |= objc_class_flag_resolved;
    __objc_class_register(cls);
    __objc_category_attach();
    __objc_category_load();
  }
  objc_sync_exit((id)&__objc_exec_class);
}

void objc_disposeClassPair(Class cls) {
  if (!cls || !(__objc_flags(cls) & objc_class_flag_dynamic) ||
      (__objc_flags(cls) & objc_class_flag_meta)) return;
  objc_sync_enter((id)&__objc_exec_class);
  registry_each(entry, classes) {
    if (((Class)entry->value)->superclass == cls) {
      objc_sync_exit((id)&__objc_exec_class);
      return;
    }
  }
  objc_sync_enter((id)&classes);
  struct registration *previous = NULL;
  registry_each(entry, classes) {
    if (entry->value == cls) {
      if (previous) previous->next = entry->next;
      else classes.first = entry->next;
      if (classes.last == entry) classes.last = previous;
      sys_free(entry);
      break;
    }
    previous = entry;
  }
  objc_sync_exit((id)&classes);
  __objc_forget_methods(cls);
  __objc_category_detach(cls);
  __objc_forget_methods(cls->metaclass);
  while (cls->protocols) {
    struct objc_protocol_list *node = cls->protocols;
    cls->protocols = node->next;
    sys_free(node);
  }
  objc_removeAssociatedObjects((id)cls);
  objc_removeAssociatedObjects((id)cls->metaclass);
  sys_free(cls->ivars);
  sys_free(cls->metaclass);
  sys_free(cls);
  objc_sync_exit((id)&__objc_exec_class);
}
