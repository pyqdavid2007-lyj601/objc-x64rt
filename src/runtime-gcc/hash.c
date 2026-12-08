// SPDX-License-Identifier: Apache-2.0 AND MIT-0
// Modified by objc-x64rt.
#include "hash.h"
#include <runtime-sys/sys.h>
#include <string.h>

struct entry {
  Class cls;
  Method method;
  struct entry *next;
  Method owned;
};

static struct entry *buckets[512];
static struct entry initial_entries[512];
static size_t used;

static struct entry **bucket_for(Class cls, const char *name) {
  size_t hash = (uintptr_t)cls >> 4;
  for (const char *p = name; *p; ++p)
    hash = hash * 31 + (unsigned char)*p;
  return &buckets[hash % 512];
}

static struct entry *find(struct entry **bucket, Class cls, const char *name) {
  for (struct entry *e = __atomic_load_n(bucket, __ATOMIC_ACQUIRE); e; e = e->next) {
    Method method = __atomic_load_n(&e->method, __ATOMIC_ACQUIRE);
    if (e->cls == cls && (method->name == name || strcmp(method->name, name) == 0))
      return e;
  }
  return NULL;
}

Method __objc_hash_lookup(Class cls, const char *name) {
  objc_sync_enter((id)buckets);
  struct entry *e = find(bucket_for(cls, name), cls, name);
  Method result = e ? __atomic_load_n(&e->method, __ATOMIC_ACQUIRE) : NULL;
  objc_sync_exit((id)buckets);
  return result;
}

Method __objc_hash_register(Class cls, Method method, BOOL override) {
  struct entry **bucket = bucket_for(cls, method->name);
  objc_sync_enter((id)buckets);
  struct entry *e = find(bucket, cls, method->name);
  if (!e) {
    e = used < 512 ? &initial_entries[used++] : sys_malloc(sizeof(*e));
    if (!e) {
      objc_sync_exit((id)buckets);
      sys_panicf("Cannot register method %s", method->name);
      return NULL;
    }
    *e = (struct entry){cls, method, *bucket, override ? NULL : method};
    __atomic_store_n(bucket, e, __ATOMIC_RELEASE);
  } else if (override) {
    __atomic_store_n(&e->method, method, __ATOMIC_RELEASE);
  }
  Method result = e->method;
  objc_sync_exit((id)buckets);
  return result;
}

Method *class_copyMethodList(Class cls, unsigned *count) {
  objc_sync_enter((id)buckets);
  unsigned n = 0;
  for (size_t i = 0; i < 512; ++i)
    for (struct entry *e = buckets[i]; e; e = e->next)
      if (e->cls == cls) ++n;
  Method *result = n ? sys_malloc(sizeof(*result) * ((size_t)n + 1)) : NULL;
  unsigned written = 0;
  if (result) {
    for (size_t i = 0; i < 512; ++i)
      for (struct entry *e = buckets[i]; e; e = e->next)
        if (e->cls == cls) result[written++] = e->method;
    result[written] = NULL;
  }
  objc_sync_exit((id)buckets);
  if (count) *count = written;
  return result;
}

void __objc_forget_methods(Class cls) {
  objc_sync_enter((id)buckets);
  for (size_t i = 0; i < 512; ++i) {
    struct entry **link = &buckets[i];
    while (*link) {
      struct entry *e = *link;
      if (e->cls != cls) { link = &e->next; continue; }
      __atomic_store_n(link, e->next, __ATOMIC_RELEASE);
      sys_free(e->owned);
      if ((uintptr_t)e < (uintptr_t)initial_entries ||
          (uintptr_t)e >= (uintptr_t)(initial_entries + 512)) sys_free(e);
    }
  }
  objc_sync_exit((id)buckets);
}

void __objc_index_methods(Class cls, struct objc_method_list *list) {
  for (; list; list = list->next)
    for (int i = 0; i < list->count; ++i)
      __objc_hash_register(cls, &list->methods[i], YES);
}
