// SPDX-License-Identifier: MIT-0
#include <CoreFoundation/CoreFoundation.h>
#include <string.h>

int main(void) {
  CFData data = {0};
  char input[] = "abc";
  if (!CFDataAppendBytes(&data, NULL, 0) ||
      !CFDataAppendBytes(&data, input, 3))
    return 1;
  input[0] = 'z';
  if (!CFDataAppendBytes(&data, data.bytes + 1, 2) ||
      data.length != 5 || memcmp(data.bytes, "abcbc", 5))
    return 2;
  uint8_t *original = data.bytes;
  if (CFDataSetCapacity(&data, 4) ||
      CFDataSetCapacity(&data, SIZE_MAX) ||
      CFDataAppendBytes(&data, original, SIZE_MAX) ||
      data.bytes != original || data.length != 5 || data.capacity != 5)
    return 3;
  CFData owned = CFDataTake(&data);
  if (owned.bytes != original || data.bytes || data.length || data.capacity)
    return 4;
  CFDataDestroy(&owned);
  CFArray array = {0};
  CFDictionary dictionary = {0};
  if (!CFArrayAppend(&array, input) || !CFArrayAppend(&array, &owned) ||
      !CFArrayRemove(&array, 0) || array.count != 1 || array.items[0] != &owned) return 5;
  CFStringView key = CFStringFromCString(input);
  if (!CFDictionarySet(&dictionary, key, &array)) return 6;
  input[0] = 'a';
  key = CFStringFromCString("zbc");
  if (CFDictionaryGet(&dictionary, key) != &array ||
      !CFDictionaryRemove(&dictionary, key) || CFDictionaryGet(&dictionary, key)) return 7;
  CFDictionaryDestroy(&dictionary);
  CFArrayDestroy(&array);
  CFNumber large = {CFNumberUnsigned, {.natural = UINT64_MAX}};
  CFNumber rounded = {CFNumberFloating, {.real = 0x1p64}};
  if (CFNumberEqual(large, rounded) || !CFStringCopyCString(key, &owned) ||
      owned.length != 4 || strcmp((const char *)owned.bytes, "zbc")) return 8;
  CFDataDestroy(&owned);
  CFString text = {0};
  if (!CFStringAppend(&text, CFStringFromCString("xy")) ||
      !CFStringAppend(&text, CFStringGetView(&text)) ||
      !CFStringEqual(CFStringGetView(&text), CFStringFromCString("xyxy"))) return 9;
  CFStringDestroy(&text);
  return owned.bytes || owned.length || owned.capacity;
}
