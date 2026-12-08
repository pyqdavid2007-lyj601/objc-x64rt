// SPDX-License-Identifier: MIT-0
#include "api.h"
#include <runtime-sys/sys.h>

/* GNUstep legacy dispatch reads the fifth field of the returned slot.
   Keep each published slot immutable across nested sends and task switches. */
struct slot {
  Class owner, cached;
  const char *types;
  unsigned version;
  IMP method;
  struct slot *next;
};

static struct slot *slots[128];

static struct slot *slot_for(IMP method) {
  struct slot **bucket = &slots[((uintptr_t)method >> 4) % 128];
  objc_sync_enter((id)bucket);
  struct slot *slot = *bucket;
  while (slot && slot->method != method)
    slot = slot->next;
  if (!slot) {
    slot = sys_malloc(sizeof(*slot));
    if (!slot) sys_panicf("Cannot allocate Objective-C++ dispatch slot");
    else {
      *slot = (struct slot){.method = method, .next = *bucket};
      *bucket = slot;
    }
  }
  objc_sync_exit((id)bucket);
  return slot;
}

extern IMP objc_msg_lookup(id, SEL);
extern IMP objc_msg_lookup_super(struct objc_super *, SEL);

struct slot *objc_msg_lookup_sender(id *receiver, SEL selector, id sender OBJC_UNUSED) {
  return slot_for(objc_msg_lookup(*receiver, selector));
}

struct slot *objc_slot_lookup_super(struct objc_super *super, SEL selector) {
  return slot_for(objc_msg_lookup_super(super, selector));
}
