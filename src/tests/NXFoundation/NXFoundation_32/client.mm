// SPDX-License-Identifier: MIT-0
#include "bytes.hpp"
#include <Foundation/Foundation.h>
#include <string.h>

#if !__has_feature(objc_arc)
#error ARC client required
#endif

extern "C" bool check_data(CFData *source) {
  const uint8_t *original = source->bytes;
  NXData *data = [[NXData alloc] initTakingData:source];
  if (!data || [data bytes] != original || source->bytes ||
      strcmp(class_getName(object_getClass(data)), "NXData") != 0)
    return false;
  if (![data appendData:data])
    return false;
  Bytes bytes{static_cast<const uint8_t *>([data bytes]), [data size]};
  return bytes.size == 6 && bytes.sum() == 12 && NXArchBits() == 64;
}
