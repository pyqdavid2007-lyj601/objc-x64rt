// SPDX-License-Identifier: MIT-0
#pragma once
#include <Foundation/Retain+Protocol.h>

static inline void nx_release_local(id *value) { [*value release]; }
#define NX_OWNED __attribute__((cleanup(nx_release_local)))

static inline id nx_take_local(id *value) {
  id result = *value;
  *value = nil;
  return result;
}
