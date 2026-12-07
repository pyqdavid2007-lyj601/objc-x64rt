// SPDX-License-Identifier: Apache-2.0 AND MIT-0
// Modified by objc-x64rt.
#include "class.h"
#include "api.h"
#include "hash.h"
#include "protocol.h"
#include <objc/objc.h>
#include <runtime-sys/sys.h>
#include <string.h>

#define CLASS_TABLE_SIZE 32
objc_class_t *class_table[CLASS_TABLE_SIZE + 1];
static Method load_methods[CLASS_TABLE_SIZE];

///////////////////////////////////////////////////////////////////////////////

void __objc_class_init() {
  static BOOL init = NO;
  if (init) {
    return; // Already initialized
  }
  init = YES;

  for (int i = 0; i <= CLASS_TABLE_SIZE; i++) {
    class_table[i] = NULL;
  }
}

void __objc_class_register(objc_class_t *p) {
  if (p == NULL || p->name == NULL) {
    return;
  }
#ifdef OBJCDEBUG
  sys_printf("__objc_class_register %c[%s] @%p size=%ld\n",
             p->info & objc_class_flag_meta ? '+' : '-', p->name, p, p->size);
#endif
  for (int i = 0; i < CLASS_TABLE_SIZE; i++) {
    if (class_table[i] == p) {
      // Class is already registered, nothing to do
      return;
    }
    if (class_table[i] == NULL) {
      // Found empty slot, register the class
      class_table[i] = p;
      load_methods[i] = __objc_find_method(p->metaclass->methods, "load");

      // Register protocols for the class
      if (p->protocols != NULL) {
        __objc_protocol_list_register(p->protocols);
      }
      return;
    }

    // Check for duplicate class names
    if (strcmp(class_table[i]->name, p->name) == 0) {
      sys_panicf("Duplicate class named: %s", p->name);
    }
  }
  sys_panicf("Class table is full, cannot register class: %s", p->name);
}

/**
 * Lookup the class in the class table by name.
 * Returns the class, or Nil if not found.
 */
objc_class_t *__objc_lookup_class(const char *name) {
  if (name == NULL) {
    return Nil;
  }
  for (int i = 0; i < CLASS_TABLE_SIZE; i++) {
    if (class_table[i] == NULL || class_table[i]->name == NULL) {
      continue; // Skip empty slots and continue searching
    }
    if (strcmp(class_table[i]->name, name) == 0) {
      return class_table[i];
    }
  }
  return Nil; // No class found
}

Class objc_lookup_class(const char *name) {
  Class cls = __objc_lookup_class(name);
  return cls && (__objc_flags(cls) & objc_class_flag_resolved) ? cls : Nil;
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
    for (int i = 0; class_table[i]; ++i) {
      Class cls = class_table[i];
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
      cls->info |= objc_class_flag_resolved;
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
    for (int i = 0; class_table[i]; ++i) {
      Class cls = class_table[i];
      if (!(__objc_flags(cls) & objc_class_flag_resolved) ||
          (__objc_flags(cls) & objc_class_flag_loaded))
        continue;
      if (cls->superclass && !(__objc_flags(cls->superclass) & objc_class_flag_loaded))
        continue;
      cls->info |= objc_class_flag_loaded;
      __objc_call_load(cls, load_methods[i]);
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

void *objc_destructInstance(id object) {
  for (Class cls = object_getClass(object); cls; cls = cls->superclass) {
    // Each .cxx_destruct cleans only the ivars declared by its own class.
    Method method = __objc_hash_lookup(cls, ".cxx_destruct");
    if (method) {
      void (*destroy)(id, SEL) = (void (*)(id, SEL))method_getImplementation(method);
      destroy(object, method_getName(method));
    }
  }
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
