// SPDX-License-Identifier: MIT-0
#pragma once
#include <Foundation/Foundation.h>

@interface ARCNumberBox : NXNumber {
  NXNumber *_number;
  __weak NXNumber *_observer;
  int32_t (^_reader)(void);
  uint8_t _bias;
}
- (id)initWithNumber:(NXNumber *)number bias:(uint8_t)bias;
- (void)observe:(NXNumber *)number;
- (BOOL)observes:(NXNumber *)number;
- (void)captureStrongly:(NXNumber *)number;
- (void)captureWeakly:(NXNumber *)number;
- (int32_t)capturedValue;
@end

@interface ARCOffsetBox : ARCNumberBox {
  uint8_t _offset;
}
- (void)setOffset:(uint8_t)value;
@end
