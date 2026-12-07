// SPDX-License-Identifier: Apache-2.0 AND MIT-0
// Modified by objc-x64rt.
#include <objc/objc.h>
#include <runtime-sys/sys.h>

struct monitor {
  id object;
  sys_thread_state_t *owner;
  size_t depth;
  struct monitor *next;
};

static struct monitor buckets[32];
static bool registry_locked;

static struct monitor *bucket_for(id obj) {
  return &buckets[((uintptr_t)obj >> 3) % 32];
}

static void lock_registry(void) {
  while (__atomic_test_and_set(&registry_locked, __ATOMIC_ACQUIRE))
    sys_thread_yield();
}

static void unlock_registry(void) {
  __atomic_clear(&registry_locked, __ATOMIC_RELEASE);
}

/**
 * @brief Acquire a lock on the specified object for thread synchronization.
 */
int objc_sync_enter(id obj) {
  if (obj == nil) {
    return -1; // Error code for nil object
  }
  sys_thread_state_t *self = sys_thread_current();
  struct monitor *bucket = bucket_for(obj);
  for (;;) {
    lock_registry();
    struct monitor *m = bucket;
    while (m && m->object != obj)
      m = m->next;
    if (!m) {
      m = bucket;
      if (bucket->object) {
        m = sys_malloc(sizeof(*m));
        if (!m) {
          unlock_registry();
          sys_panicf("Cannot allocate object monitor");
          return -1;
        }
        m->next = bucket->next;
        bucket->next = m;
      }
      m->object = obj;
      m->owner = self;
      m->depth = 0;
    }
    if (m->owner == self) {
      ++m->depth;
      unlock_registry();
      return 0;
    }
    unlock_registry();
    sys_thread_yield();
  }
}

/**
 * @brief Release a lock on the specified object.
 */
int objc_sync_exit(id obj) {
  if (obj == nil) {
    return -1; // Error code for nil object
  }
  struct monitor *bucket = bucket_for(obj);
  lock_registry();
  struct monitor *prev = NULL;
  struct monitor *m = bucket;
  while (m && m->object != obj) {
    prev = m;
    m = m->next;
  }
  if (!m || m->owner != sys_thread_current()) {
    unlock_registry();
    return -1;
  }
  if (--m->depth == 0) {
    if (prev) {
      prev->next = m->next;
      sys_free(m);
    } else {
      m->object = nil;
      m->owner = NULL;
    }
  }
  unlock_registry();
  return 0;
}
