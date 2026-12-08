// SPDX-License-Identifier: MIT-0
#include "blocks.h"
#include "arc.h"
#include <objc/objc.h>
#include <Block.h>
#include <Foundation/Retain+Protocol.h>

struct association {
  id owner, value;
  const void *key;
  objc_AssociationPolicy policy;
  struct association *next;
};

static struct association *buckets[64];

static struct association **bucket_for(id object) {
  return &buckets[((uintptr_t)object >> 4) % 64];
}

static void release_value(id value, objc_AssociationPolicy policy) {
  if (policy == OBJC_ASSOCIATION_ASSIGN) return;
  if (is_block(value)) _Block_release(value);
  else [(id<RetainProtocol>)value release];
}

void objc_setAssociatedObject(id object, const void *key, id value, objc_AssociationPolicy policy) {
  if (!object) return;
  if (value && policy != OBJC_ASSOCIATION_ASSIGN) {
    if (is_block(value)) value = _Block_copy(value);
    else if (policy == OBJC_ASSOCIATION_COPY || policy == OBJC_ASSOCIATION_COPY_NONATOMIC)
      value = [value copy];
    else value = [(id<RetainProtocol>)value retain];
    if (!value) return;
  }
  struct association **bucket = bucket_for(object);
  objc_sync_enter((id)bucket);
  struct association **link = bucket;
  while (*link && ((*link)->owner != object || (*link)->key != key)) link = &(*link)->next;
  struct association *entry = *link;
  id old = nil;
  objc_AssociationPolicy old_policy = OBJC_ASSOCIATION_ASSIGN;
  if (entry) {
    old = entry->value;
    old_policy = entry->policy;
    if (!value) {
      *link = entry->next;
      sys_free(entry);
    }
  } else if (value) {
    entry = sys_malloc(sizeof(*entry));
    if (!entry) {
      objc_sync_exit((id)bucket);
      release_value(value, policy);
      sys_panicf("Cannot allocate association");
      return;
    }
    *link = entry;
    *entry = (struct association){.owner = object, .key = key};
  }
  if (value) {
    entry->value = value;
    entry->policy = policy;
  }
  objc_sync_exit((id)bucket);
  release_value(old, old_policy);
}

id objc_getAssociatedObject(id object, const void *key) {
  struct association **bucket = bucket_for(object);
  id result = nil;
  @synchronized((id)bucket) {
    for (struct association *e = *bucket; e; e = e->next) {
      if (e->owner != object || e->key != key) continue;
      result = e->value;
      if (e->policy == OBJC_ASSOCIATION_RETAIN || e->policy == OBJC_ASSOCIATION_COPY)
        result = objc_retainAutorelease(result);
      break;
    }
  }
  return result;
}

void objc_removeAssociatedObjects(id object) {
  struct association **bucket = bucket_for(object), *removed = NULL;
  objc_sync_enter((id)bucket);
  for (struct association **link = bucket; *link;) {
    struct association *entry = *link;
    if (entry->owner != object) { link = &entry->next; continue; }
    *link = entry->next;
    entry->next = removed;
    removed = entry;
  }
  objc_sync_exit((id)bucket);
  while (removed) {
    struct association *next = removed->next;
    release_value(removed->value, removed->policy);
    sys_free(removed);
    removed = next;
  }
}
