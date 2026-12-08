// SPDX-License-Identifier: MIT-0
#include "api.h"
#include <runtime-sys/sys.h>
#include <string.h>

struct interned_selector {
  struct objc_selector selector;
  struct interned_selector *next;
  char name[];
};

static struct interned_selector *buckets[128];
static char selector_lock;

SEL sel_registerName(const char *name) {
  if (!name)
    return NULL;
  unsigned hash = 0;
  for (const char *p = name; *p; ++p)
    hash = hash * 31 + (unsigned char)*p;
  struct interned_selector **bucket = &buckets[hash % 128];
  objc_sync_enter((id)&selector_lock);
  struct interned_selector *entry = *bucket;
  while (entry && strcmp(entry->name, name))
    entry = entry->next;
  if (!entry) {
    size_t size = strlen(name) + 1;
    entry = sys_malloc(sizeof(*entry) + size);
    if (!entry) {
      objc_sync_exit((id)&selector_lock);
      sys_panicf("Cannot intern selector %s", name);
      return NULL;
    }
    memcpy(entry->name, name, size);
    entry->selector = (struct objc_selector){entry->name, NULL};
    entry->next = *bucket;
    *bucket = entry;
  }
  objc_sync_exit((id)&selector_lock);
  return &entry->selector;
}

const char *sel_getName(SEL sel) { return sel ? sel->sel_id : NULL; }

BOOL sel_isEqual(SEL a, SEL b) {
  return a == b || (a && b && a->sel_id == b->sel_id);
}

#if defined(__x86_64__) && defined(__ELF__)
bool __objc_is_selector_argument(const void *argument) {
  const void *word;
  memcpy(&word, argument, sizeof(word));
  objc_sync_enter((id)&selector_lock);
  bool mapped = false;
  for (size_t i = 0; i < 128 && !mapped; ++i) {
    for (struct interned_selector *entry = buckets[i]; entry; entry = entry->next) {
      if (word == entry->name) { mapped = true; break; }
    }
  }
  objc_sync_exit((id)&selector_lock);
  return mapped;
}
#endif
