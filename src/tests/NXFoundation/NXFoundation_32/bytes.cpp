// SPDX-License-Identifier: MIT-0
#include "bytes.hpp"

unsigned Bytes::sum() const noexcept {
  unsigned result = 0;
  for (size_t i = 0; i < size; ++i)
    result += data[i];
  return result;
}
