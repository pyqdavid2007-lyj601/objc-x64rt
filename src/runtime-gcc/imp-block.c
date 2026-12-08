// SPDX-License-Identifier: MIT-0
#include "blocks.h"
#include <Block.h>
#include <objc/mutex.h>

extern const char __objc_imp_trampolines[];
__attribute__((visibility("hidden"))) id __objc_imp_blocks[256];

static size_t slot_of(IMP imp) {
  uintptr_t offset = (uintptr_t)imp - (uintptr_t)__objc_imp_trampolines;
  return offset % 16 == 0 ? offset / 16 : SIZE_MAX;
}

IMP imp_implementationWithBlock(id block) {
  if (!is_block(block)) return NULL;
  id copy = _Block_copy(block);
  if (!copy) return NULL;
  objc_sync_enter((id)__objc_imp_blocks);
  IMP imp = NULL;
  for (size_t i = 0; i < 256; ++i) {
    if (!__objc_imp_blocks[i]) {
      __atomic_store_n(&__objc_imp_blocks[i], copy, __ATOMIC_RELEASE);
      imp = (IMP)(__objc_imp_trampolines + i * 16);
      break;
    }
  }
  objc_sync_exit((id)__objc_imp_blocks);
  if (!imp) _Block_release(copy);
  return imp;
}

id imp_getBlock(IMP imp) {
  size_t slot = slot_of(imp);
  return slot < 256 ? __atomic_load_n(&__objc_imp_blocks[slot], __ATOMIC_ACQUIRE) : nil;
}

BOOL imp_removeBlock(IMP imp) {
  size_t slot = slot_of(imp);
  if (slot >= 256) return NO;
  objc_sync_enter((id)__objc_imp_blocks);
  id block = __atomic_exchange_n(&__objc_imp_blocks[slot], nil, __ATOMIC_ACQ_REL);
  objc_sync_exit((id)__objc_imp_blocks);
  _Block_release(block);
  return block != nil;
}
