// SPDX-License-Identifier: MIT-0
#pragma once
#ifdef __cplusplus
extern "C" {
#endif

typedef void (*ThrowAction)(void);
void through_cpp(ThrowAction action, unsigned *destroyed);
void through_mrc(ThrowAction action);
void through_arc(ThrowAction action);
void raise_cpp(void);
int catch_cpp(ThrowAction action);

#ifdef __cplusplus
}
#endif
