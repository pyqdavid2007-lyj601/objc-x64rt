// SPDX-License-Identifier: MIT-0
#pragma once
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/* Zero-initialize before use. One owner per buffer; transfer with CFDataTake. */
typedef struct {
  uint8_t *bytes;
  size_t length;
  size_t capacity;
} CFData;

bool CFDataSetCapacity(CFData *data, size_t capacity);
/* Copies the input, including a slice of data itself. Failure leaves data intact. */
bool CFDataAppendBytes(CFData *data, const void *bytes, size_t length);
CFData CFDataTake(CFData *source);
void CFDataDestroy(CFData *data);

#ifdef __cplusplus
}
#endif
