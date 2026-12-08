// SPDX-License-Identifier: MIT-0
#include "unwind.h"

struct Left { virtual ~Left() = default; int pad = 2; };
struct Error { virtual ~Error() = default; int value = 73; };
struct alignas(64) Derived : Left, Error {};

void through_cpp(ThrowAction action, unsigned *destroyed) {
  struct Guard {
    unsigned *count;
    ~Guard() { ++*count; }
  } guard{destroyed};
  action();
}

void raise_cpp(void) {
  // The thrown object uses normal exception alignment; test over-aligned new independently.
  struct Raised : Left, Error {};
  throw Raised{};
}

int catch_cpp(ThrowAction action) {
  Error *base = new Derived;
  auto *derived = dynamic_cast<Derived *>(base);
  bool aligned = derived && reinterpret_cast<__UINTPTR_TYPE__>(derived) % alignof(Derived) == 0;
  delete base;
  if (!aligned)
    return -1;
  try {
    try { action(); }
    catch (const Error &) { throw; }
  } catch (const Error &error) {
    return error.value;
  }
  return 0;
}
