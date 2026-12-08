// SPDX-License-Identifier: MIT-0
#include <CoreFoundation/CFValue.h>
#include <string.h>

CFStringView CFStringGetView(const CFString *string) {
  const CFData *data = &string->storage;
  return (CFStringView){data->bytes ? (const char *)data->bytes : "", data->length};
}

bool CFStringAppend(CFString *string, CFStringView suffix) {
  CFData *data = &string->storage;
  if (!suffix.length) return true;
  if (!suffix.bytes || suffix.length >= SIZE_MAX - data->length) return false;
  size_t length = data->length + suffix.length;
  if (length >= data->capacity) {
    CFData grown = {0};
    if (!CFDataSetCapacity(&grown, length + 1)) return false;
    if (data->length) memcpy(grown.bytes, data->bytes, data->length);
    memcpy(grown.bytes + data->length, suffix.bytes, suffix.length);
    CFDataDestroy(data);
    *data = grown;
  } else {
    memmove(data->bytes + data->length, suffix.bytes, suffix.length);
  }
  data->length = length;
  data->bytes[length] = 0;
  return true;
}

void CFStringDestroy(CFString *string) { CFDataDestroy(&string->storage); }

CFStringView CFStringFromCString(const char *text) {
  return (CFStringView){text, text ? strlen(text) : 0};
}

bool CFStringEqual(CFStringView a, CFStringView b) {
  return a.length == b.length && (!a.length || !memcmp(a.bytes, b.bytes, a.length));
}

uintptr_t CFStringHash(CFStringView string) {
  uintptr_t hash = 5381;
  for (size_t i = 0; i < string.length; ++i)
    hash = hash * 33 + (unsigned char)string.bytes[i];
  return hash;
}

bool CFStringCopyCString(CFStringView string, CFData *destination) {
  if (string.length == SIZE_MAX) return false;
  CFData copy = {0};
  if (!CFDataSetCapacity(&copy, string.length + 1)) return false;
  if (string.length) memcpy(copy.bytes, string.bytes, string.length);
  copy.bytes[string.length] = 0;
  copy.length = string.length + 1;
  bool ok = CFDataAppendBytes(destination, copy.bytes, copy.length);
  CFDataDestroy(&copy);
  return ok;
}

double CFNumberGetDouble(CFNumber n) {
  if (n.kind == CFNumberSigned) return (double)n.value.integer;
  if (n.kind == CFNumberUnsigned) return (double)n.value.natural;
  return n.value.real;
}

bool CFNumberEqual(CFNumber a, CFNumber b) {
  if (b.kind == CFNumberFloating && a.kind != b.kind) return CFNumberEqual(b, a);
  if (a.kind == CFNumberFloating) {
    double x = a.value.real;
    if (b.kind == CFNumberFloating) return x == b.value.real;
    if (b.kind == CFNumberSigned)
      return x >= -0x1p63 && x < 0x1p63 && (int64_t)x == b.value.integer && x == (double)b.value.integer;
    return x >= 0 && x < 0x1p64 && (uint64_t)x == b.value.natural && x == (double)b.value.natural;
  }
  if (a.kind == CFNumberSigned && b.kind == CFNumberSigned) return a.value.integer == b.value.integer;
  if (a.kind == CFNumberUnsigned && b.kind == CFNumberUnsigned) return a.value.natural == b.value.natural;
  if (a.kind == CFNumberUnsigned) return CFNumberEqual(b, a);
  return a.value.integer >= 0 && (uint64_t)a.value.integer == b.value.natural;
}
