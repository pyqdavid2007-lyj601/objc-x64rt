// SPDX-License-Identifier: MIT-0
#include <CoreFoundation/CFData.h>
#include <stdlib.h>
#include <string.h>

bool CFDataSetCapacity(CFData *data, size_t capacity) {
  if (capacity < data->length)
    return false;
  if (capacity == data->capacity)
    return true;
  uint8_t *buffer = capacity ? malloc(capacity) : NULL;
  if (capacity && !buffer)
    return false;
  if (data->length)
    memcpy(buffer, data->bytes, data->length);
  free(data->bytes);
  data->bytes = buffer;
  data->capacity = capacity;
  return true;
}

bool CFDataAppendBytes(CFData *data, const void *bytes, size_t length) {
  if (!length)
    return true;
  if (!bytes || length > SIZE_MAX - data->length)
    return false;
  if (length > data->capacity - data->length) {
    if (length > SIZE_MAX - data->capacity)
      return false;
    /* Keep an aliased source alive until both copies are complete. */
    CFData grown = {0};
    if (!CFDataSetCapacity(&grown, data->capacity + length))
      return false;
    if (data->length)
      memcpy(grown.bytes, data->bytes, data->length);
    memcpy(grown.bytes + data->length, bytes, length);
    grown.length = data->length + length;
    free(data->bytes);
    *data = grown;
  } else {
    memmove(data->bytes + data->length, bytes, length);
    data->length += length;
  }
  return true;
}

CFData CFDataTake(CFData *source) {
  CFData result = *source;
  *source = (CFData){0};
  return result;
}

void CFDataDestroy(CFData *data) {
  free(data->bytes);
  *data = (CFData){0};
}
