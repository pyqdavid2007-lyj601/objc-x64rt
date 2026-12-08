// SPDX-License-Identifier: MIT-0
#pragma once
#include "CFData.h"

#ifdef __cplusplus
extern "C" {
#endif

typedef struct { const char *bytes; size_t length; } CFStringView;
/* Owned UTF-8 storage. Views borrow the bytes until the next mutation. */
typedef struct { CFData storage; } CFString;
CFStringView CFStringGetView(const CFString *string);
bool CFStringAppend(CFString *string, CFStringView suffix);
void CFStringDestroy(CFString *string);
CFStringView CFStringFromCString(const char *text);
bool CFStringEqual(CFStringView a, CFStringView b);
uintptr_t CFStringHash(CFStringView string);
/* Appends the UTF-8 bytes and a trailing NUL to the destination. */
bool CFStringCopyCString(CFStringView string, CFData *destination);

typedef enum { CFNumberSigned, CFNumberUnsigned, CFNumberFloating } CFNumberKind;
typedef struct {
  CFNumberKind kind;
  union { int64_t integer; uint64_t natural; double real; } value;
} CFNumber;
bool CFNumberEqual(CFNumber a, CFNumber b);
double CFNumberGetDouble(CFNumber number);

#ifdef __cplusplus
}
#endif
