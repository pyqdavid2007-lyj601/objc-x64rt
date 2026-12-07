// SPDX-License-Identifier: MIT-0
#include "box.h"

@implementation ARCNumberBox
- (id)initWithNumber:(NXNumber *)number bias:(uint8_t)bias {
  self = [super init];
  if (self) {
    _number = number;
    _bias = bias;
  }
  return self;
}
- (int32_t)int32Value { return [_number int32Value] + _bias; }
- (void)observe:(NXNumber *)number { _observer = number; }
- (BOOL)observes:(NXNumber *)number { return _observer == number; }
- (void)captureStrongly:(NXNumber *)number {
  _reader = ^{ return [number int32Value]; };
}
- (void)captureWeakly:(NXNumber *)number {
  __weak NXNumber *weak = number;
  _reader = ^{ return [weak int32Value]; };
}
- (int32_t)capturedValue { return _reader ? _reader() : 0; }
@end

@implementation ARCOffsetBox
- (void)setOffset:(uint8_t)value { _offset = value; }
- (int32_t)int32Value { return [super int32Value] + _offset; }
@end
