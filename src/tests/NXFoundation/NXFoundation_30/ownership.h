// SPDX-License-Identifier: MIT-0
#pragma once
#include <stdint.h>
@class NXObject, NXNumber;

void arc_hold(NXObject *object);
NXObject *arc_take(void) __attribute__((ns_returns_retained));
int32_t arc_number_value(NXNumber *number);
NXNumber *arc_make_number(int32_t value) __attribute__((ns_returns_retained));
typedef int32_t (^ARCReader)(void);
ARCReader arc_reader(NXNumber *number);
NXObject *arc_identity(NXObject *object);
int32_t arc_scoped_value(void);
