// SPDX-License-Identifier: MIT-0
#include <CoreFoundation/CFCollection.h>
#include <stdlib.h>
#include <string.h>

bool CFArraySetCapacity(CFArray *array, size_t capacity) {
  if (capacity < array->count || capacity > SIZE_MAX / sizeof(void *)) return false;
  if (capacity == array->capacity) return true;
  void **items = capacity ? malloc(capacity * sizeof(*items)) : NULL;
  if (capacity && !items) return false;
  if (array->count) memcpy(items, array->items, array->count * sizeof(*items));
  free(array->items);
  array->items = items;
  array->capacity = capacity;
  return true;
}

bool CFArrayAppend(CFArray *array, void *value) {
  if (array->count == array->capacity &&
      !CFArraySetCapacity(array, array->capacity + array->capacity / 2 + 1)) return false;
  array->items[array->count++] = value;
  return true;
}

bool CFArrayRemove(CFArray *array, size_t index) {
  if (index >= array->count) return false;
  --array->count;
  memmove(array->items + index, array->items + index + 1, (array->count - index) * sizeof(void *));
  return true;
}

void CFArrayDestroy(CFArray *array) {
  free(array->items);
  *array = (CFArray){0};
}

static size_t find_key(const CFDictionary *dictionary, CFStringView key) {
  for (size_t i = 0; i < dictionary->entries.count; ++i) {
    const CFDictionaryEntry *entry = dictionary->entries.items[i];
    if (CFStringEqual(entry->key, key)) return i;
  }
  return SIZE_MAX;
}

bool CFDictionarySet(CFDictionary *dictionary, CFStringView key, void *value) {
  size_t i = find_key(dictionary, key);
  if (i != SIZE_MAX) {
    ((CFDictionaryEntry *)dictionary->entries.items[i])->value = value;
    return true;
  }
  if (key.length >= SIZE_MAX - sizeof(CFDictionaryEntry)) return false;
  CFDictionaryEntry *entry = malloc(sizeof(*entry) + key.length + 1);
  if (!entry) return false;
  char *text = (char *)(entry + 1);
  if (key.length) memcpy(text, key.bytes, key.length);
  text[key.length] = 0;
  *entry = (CFDictionaryEntry){{text, key.length}, value};
  if (CFArrayAppend(&dictionary->entries, entry)) return true;
  free(entry);
  return false;
}

const CFDictionaryEntry *CFDictionaryEntryAt(const CFDictionary *dictionary, size_t index) {
  return index < dictionary->entries.count ? dictionary->entries.items[index] : NULL;
}

void *CFDictionaryGet(const CFDictionary *dictionary, CFStringView key) {
  const CFDictionaryEntry *entry = CFDictionaryEntryAt(dictionary, find_key(dictionary, key));
  return entry ? entry->value : NULL;
}

bool CFDictionaryRemove(CFDictionary *dictionary, CFStringView key) {
  size_t i = find_key(dictionary, key);
  if (i == SIZE_MAX) return false;
  free(dictionary->entries.items[i]);
  return CFArrayRemove(&dictionary->entries, i);
}

void CFDictionaryDestroy(CFDictionary *dictionary) {
  for (size_t i = 0; i < dictionary->entries.count; ++i) free(dictionary->entries.items[i]);
  CFArrayDestroy(&dictionary->entries);
}
