// SPDX-License-Identifier: MIT-0
#pragma once
#include <memory>
#include <new>

namespace objcxx_detail {
template<class T>
class ivar_guard {
  T *address;
  const bool &complete;
public:
  ivar_guard(T &field, const bool &finished) : address(std::addressof(field)), complete(finished) {
    ::new (static_cast<void *>(address)) T;
  }
  ~ivar_guard() { if (!complete) std::destroy_at(address); }
  ivar_guard(const ivar_guard &) = delete;
};
}
