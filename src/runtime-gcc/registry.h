// SPDX-License-Identifier: MIT-0
#pragma once
#include "api.h"
#include <runtime-sys/sys.h>

struct registration {
  void *value;
  Method load;
  Class attached;
  struct registration *next;
};

struct registry {
  struct registration *first, *last;
};

/* Registration is serialized by the module loader; readers may look up
   earlier entries while a module is being added. Published nodes never move. */
static inline struct registration *registry_append(struct registry *table, void *value, Method load) {
  struct registration *entry = sys_malloc(sizeof(*entry));
  if (!entry) {
    sys_panicf("Cannot allocate runtime metadata");
    return NULL;
  }
  *entry = (struct registration){.value = value, .load = load};
  struct registration **link = table->last ? &table->last->next : &table->first;
  __atomic_store_n(link, entry, __ATOMIC_RELEASE);
  table->last = entry;
  return entry;
}

#define registry_each(entry, table) \
  for (struct registration *entry = __atomic_load_n(&(table).first, __ATOMIC_ACQUIRE); \
       entry; entry = __atomic_load_n(&entry->next, __ATOMIC_ACQUIRE))
