// SPDX-License-Identifier: MIT-0
#pragma once
#include "CFValue.h"

#ifdef __cplusplus
extern "C" {
#endif

/* Zero-initialize both containers. Values are borrowed; keys are copied. */
typedef struct { void **items; size_t count, capacity; } CFArray;
bool CFArraySetCapacity(CFArray *array, size_t capacity);
bool CFArrayAppend(CFArray *array, void *value);
bool CFArrayRemove(CFArray *array, size_t index);
void CFArrayDestroy(CFArray *array);

typedef struct { CFArray entries; } CFDictionary;
typedef struct { CFStringView key; void *value; } CFDictionaryEntry;
bool CFDictionarySet(CFDictionary *dictionary, CFStringView key, void *value);
void *CFDictionaryGet(const CFDictionary *dictionary, CFStringView key);
bool CFDictionaryRemove(CFDictionary *dictionary, CFStringView key);
const CFDictionaryEntry *CFDictionaryEntryAt(const CFDictionary *dictionary, size_t index);
void CFDictionaryDestroy(CFDictionary *dictionary);

#ifdef __cplusplus
}
#endif
