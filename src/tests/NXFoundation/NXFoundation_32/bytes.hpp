// SPDX-License-Identifier: MIT-0
#pragma once
#include <stddef.h>
#include <stdint.h>

static_assert(__cplusplus > 202302L, "C++26 mode required");

struct Bytes {
  const uint8_t *data;
  size_t size;
  unsigned sum() const noexcept;
};
