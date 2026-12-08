// SPDX-License-Identifier: MIT-0
#pragma once
#include <objc/runtime.h>

struct NXWeakSlot {
  id *address;
  struct NXWeakSlot *next;
};

void __objc_lock_weak_slots(void);
void __objc_unlock_weak_slots(void);
void __objc_clear_weak_slots(struct NXWeakSlot **head);
struct NXWeakSlot **__objc_block_weak_slots(id block);
bool __objc_block_alive(id block);
