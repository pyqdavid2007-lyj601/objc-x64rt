// SPDX-License-Identifier: Apache-2.0 AND MIT-0
// Modified by objc-x64rt.
#include "hash.h"
#include <runtime-sys/sys.h>
#include <string.h>

struct entry {
  Class cls;
  Method method;
  struct entry *next;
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
  struct entry *e = find(bucket_for(cls, name), cls, name);
  return e ? __atomic_load_n(&e->method, __ATOMIC_ACQUIRE) : NULL;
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
    *e = (struct entry){cls, method, *bucket};
    __atomic_store_n(bucket, e, __ATOMIC_RELEASE);
  } else if (override) {
    __atomic_store_n(&e->method, method, __ATOMIC_RELEASE);
  }
  Method result = e->method;
  objc_sync_exit((id)buckets);
  return result;
}

void __objc_index_methods(Class cls, struct objc_method_list *list) {
  for (; list; list = list->next)
    for (int i = 0; i < list->count; ++i)
      __objc_hash_register(cls, &list->methods[i], YES);
}
