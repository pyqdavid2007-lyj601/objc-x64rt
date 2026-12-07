// SPDX-License-Identifier: MIT-0
#include "weak.h"
#include <stdbool.h>

static bool locked;

void __objc_lock_weak_slots(void) {
  while (__atomic_test_and_set(&locked, __ATOMIC_ACQUIRE)) {
  }
}

void __objc_unlock_weak_slots(void) {
  __atomic_clear(&locked, __ATOMIC_RELEASE);
}
