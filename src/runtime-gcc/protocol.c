// SPDX-License-Identifier: Apache-2.0 AND MIT-0
// Modified by objc-x64rt.
#include "protocol.h"
#include "api.h"
#include "registry.h"
#include <objc/objc.h>
#include <runtime-sys/sys.h>
#include <string.h>

static struct registry protocols;

///////////////////////////////////////////////////////////////////////////////

objc_protocol_t *objc_getProtocol(const char *name) {
  if (!name) return NULL;
  objc_protocol_t *found = NULL;
  objc_sync_enter((id)&protocols);
  registry_each(entry, protocols) {
    objc_protocol_t *p = entry->value;
    if (strcmp(p->name, name) == 0) {
      found = p;
      break;
    }
  }
  objc_sync_exit((id)&protocols);
  return found;
}

void __objc_protocol_register(objc_protocol_t *p) {
  if (p == NULL || p->name == NULL) {
    return;
  }
#ifdef OBJCDEBUG
  sys_printf("__objc_protocol_register <%s>\n", p->name);
#endif
  objc_sync_enter((id)&protocols);
  if (!objc_getProtocol(p->name)) {
    registry_append(&protocols, p, NULL);
    __objc_protocol_list_register(p->protocol_list);
  }
  objc_sync_exit((id)&protocols);
}

BOOL class_addProtocol(Class cls, objc_protocol_t *protocol) {
  if (!cls || !protocol) return NO;
  objc_sync_enter((id)&cls->protocols);
  BOOL added = NO;
  if (!class_conformsTo(cls, protocol)) {
    struct objc_protocol_list *node = sys_malloc(sizeof(*node));
    if (node) {
      node->protocols[0] = protocol;
      node->count = 1;
      node->next = cls->protocols;
      __objc_protocol_register(protocol);
      __atomic_store_n(&cls->protocols, node, __ATOMIC_RELEASE);
      added = YES;
    }
  }
  objc_sync_exit((id)&cls->protocols);
  return added;
}

static objc_protocol_t **copy_list(struct objc_protocol_list *list, unsigned *count) {
  unsigned n = 0;
  for (struct objc_protocol_list *p = list; p; p = p->next) n += p->count;
  objc_protocol_t **items = n ? sys_malloc(((size_t)n + 1) * sizeof(*items)) : NULL;
  unsigned i = 0;
  if (items) {
    for (; list; list = list->next)
      for (size_t j = 0; j < list->count; ++j) items[i++] = list->protocols[j];
    items[i] = NULL;
  }
  if (count) *count = i;
  return items;
}

objc_protocol_t **class_copyProtocolList(Class cls, unsigned *count) {
  return copy_list(cls ? __atomic_load_n(&cls->protocols, __ATOMIC_ACQUIRE) : NULL, count);
}

objc_protocol_t **protocol_copyProtocolList(objc_protocol_t *protocol, unsigned *count) {
  return copy_list(protocol ? protocol->protocol_list : NULL, count);
}

objc_protocol_t **objc_copyProtocolList(unsigned *count) {
  objc_sync_enter((id)&protocols);
  unsigned n = 0;
  registry_each(entry, protocols) ++n;
  objc_protocol_t **items = n ? sys_malloc(((size_t)n + 1) * sizeof(*items)) : NULL;
  unsigned i = 0;
  if (items) {
    registry_each(entry, protocols) items[i++] = entry->value;
    items[i] = NULL;
  }
  objc_sync_exit((id)&protocols);
  if (count) *count = i;
  return items;
}

void __objc_protocol_list_register(struct objc_protocol_list *list) {
  if (list == NULL) {
    return; // Nothing to register
  }
  for (size_t i = 0; i < list->count; i++) {
    objc_protocol_t *protocol = list->protocols[i];
    if (protocol != NULL && protocol->name != NULL) {
      __objc_protocol_register(protocol);
    }
  }
  if (list->next != NULL) {
    __objc_protocol_list_register(list->next); // Register next protocol list
  }
}

///////////////////////////////////////////////////////////////////////////////
// PUBLIC METHODS

/**
 * @brief Returns the name of a protocol.
 */
const char *proto_getName(objc_protocol_t *protocol) {
  if (protocol == NULL || protocol->name == NULL) {
    return NULL; // Cannot get name of NULL protocol
  }
  return protocol->name; // Return the name of the protocol
}

/**
 * @brief Checks if a protocol conforms to another protocol.
 */
BOOL proto_conformsTo(objc_protocol_t *protocol,
                      objc_protocol_t *otherProtocol) {
  if (protocol == NULL || otherProtocol == NULL) {
    return NO; // Cannot check conformance with NULL protocols
  }
  // Check for same protocol
  if (protocol == otherProtocol) {
    return YES; // Protocols are the same
  }
  // Check for name
  if (strcmp(protocol->name, otherProtocol->name) == 0) {
    return YES; // Protocols are the same
  }
  // Check other protocols in the list
  struct objc_protocol_list *proto = protocol->protocol_list;
  while (proto != NULL) {
    for (size_t i = 0; i < proto->count; i++) {
      if (proto_conformsTo(proto->protocols[i], otherProtocol)) {
        return YES; // Found a matching protocol
      }
    }
    proto = proto->next; // Move to next protocol list
  }
  // No matching protocol found
  return NO;
}

/**
 * @brief Checks if a class conforms to a protocol.
 */
BOOL class_conformsTo(Class cls, objc_protocol_t *otherProtocol) {
  if (cls == Nil || otherProtocol == NULL) {
    return NO; // Cannot check conformance with Nil class or NULL protocol
  }

  // Check if the class implements the protocol directly
  struct objc_protocol_list *proto = __atomic_load_n(&cls->protocols, __ATOMIC_ACQUIRE);
  while (proto != NULL) {
    for (size_t i = 0; i < proto->count; i++) {
      if (proto_conformsTo(proto->protocols[i], otherProtocol)) {
        return YES; // Found a matching protocol
      }
    }
    proto = proto->next; // Move to next protocol list
  }

  // Get superclass and check if it conforms
  Class superclass = class_getSuperclass(cls);
  if (superclass != Nil) {
    return class_conformsTo(superclass, otherProtocol); // Check superclass
  }

  // Class does not conform to the protocol
  return NO;
}
