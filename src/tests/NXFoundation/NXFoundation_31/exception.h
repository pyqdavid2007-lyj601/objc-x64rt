// SPDX-License-Identifier: MIT-0
#pragma once
#include <Foundation/Foundation.h>

@interface UnwindProbe : NXObject
@end

void arc_unwind(NXNumber *error);
void arc_throw_probe(void);
void retain_inner_pool(void);
void mrc_throw(id error);
