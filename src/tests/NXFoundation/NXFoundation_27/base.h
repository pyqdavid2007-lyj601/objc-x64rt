// SPDX-License-Identifier: MIT-0
#pragma once
#include <Foundation/Foundation.h>

typedef struct { double x; long y; } Pair;
typedef struct { long a, b, c; } Triple;

extern int load_order, init_order;
SEL value_selector(void);

@interface DispatchBase : NXObject {
  long _value;
}
@property(nonatomic) long value;
- (void *)pointer;
- (double)fraction;
- (long double)extended;
- (Pair)pair;
- (Triple)triple:(long)n;
@end

@interface DispatchBase (Resolved)
- (long)rank;
@end
