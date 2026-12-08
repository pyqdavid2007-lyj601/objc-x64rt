// SPDX-License-Identifier: MIT-0
#include <OCFoundation/OCFoundation.h>
#include "../Foundation/owned.h"
#include <limits.h>
#include <string.h>

@implementation NXData (OCFoundation)
- (size_t)length { return [self size]; }
+ (instancetype)dataWithBytes:(const void *)bytes length:(size_t)length {
  if (!bytes && length) return nil;
  return length ? [[[self alloc] initWithBytes:bytes size:length] autorelease]
                : [[[self alloc] init] autorelease];
}
- (id)copy {
  return [self size] ? [[[self class] alloc] initWithBytes:[self bytes] size:[self size]]
                     : [[[self class] alloc] init];
}
@end

@implementation NXString (OCFoundation)
+ (instancetype)stringWithCFStringView:(CFStringView)text {
  if (text.length >= UINT_MAX || (text.length && !text.bytes)) return nil;
  NXString *copy = [[self alloc] initWithCapacity:text.length + 1];
  if (copy && text.length) {
    memcpy(copy->_data, text.bytes, text.length);
    copy->_data[text.length] = 0;
    copy->_length = (unsigned)text.length;
  }
  return [copy autorelease];
}
- (const char *)UTF8String { return [self cStr]; }
- (CFStringView)CFStringView { return (CFStringView){[self cStr], [self length]}; }
@end
@implementation NXConstantString (OCFoundation)
- (const char *)UTF8String { return [self cStr]; }
- (CFStringView)CFStringView { return (CFStringView){[self cStr], [self length]}; }
@end

@implementation NXNumber (OCFoundation)
+ (instancetype)numberWithCFNumber:(CFNumber)value {
  switch (value.kind) {
  case CFNumberUnsigned: return [self numberWithUnsignedInt64:value.value.natural];
  case CFNumberSigned: return [self numberWithInt64:value.value.integer];
  case CFNumberFloating: return [self numberWithDouble:value.value.real];
  }
  return nil;
}
@end

@implementation NXArray (OCFoundation)
+ (instancetype)arrayWithCFArray:(const CFArray *)source {
  if (!source || source->count > UINT_MAX) return nil;
  return [self arrayWithObjects:(const id *)source->items count:source->count];
}
- (id)copy {
  NX_OWNED id array = [[[self class] alloc] initWithCapacity:[self count]];
  for (id value in self) {
    if (![array append:value]) return nil;
  }
  return nx_take_local(&array);
}
@end

@implementation NXMap (OCFoundation)
+ (instancetype)dictionaryWithCFDictionary:(const CFDictionary *)source {
  if (!source || source->entries.count > UINT_MAX) return nil;
  NX_OWNED id map = [[self alloc] initWithCapacity:source->entries.count];
  for (size_t i = 0; i < source->entries.count; ++i) {
    const CFDictionaryEntry *entry = CFDictionaryEntryAt(source, i);
    if (!entry->value) {
      return nil;
    }
    NXString *key = [NXString stringWithCFStringView:entry->key];
    if (!key || ![map setObject:(id)entry->value forKey:key]) return nil;
  }
  return [nx_take_local(&map) autorelease];
}
- (id)copy {
  NX_OWNED id result = [[[self class] alloc] initWithCapacity:[self count]];
  for (id key in self) {
    NX_OWNED id ownedKey = [key copy];
    if (!ownedKey || ![result setObject:[self objectForKey:key] forKey:ownedKey]) return nil;
  }
  return nx_take_local(&result);
}
@end

@implementation NXDate (OCFoundation)
- (double)timeIntervalSince1970 { return (double)_date.seconds + _date.nanoseconds / 1e9; }
- (id)copy { return [[[self class] alloc] initWithSystemDate:&_date]; }
@end

@implementation OCError
+ (instancetype)errorWithDomain:(id<NXConstantStringProtocol>)domain code:(long)code {
  if (!domain) return nil;
  OCError *error = [[self alloc] init];
  if (!error) return nil;
  error->_domain = [[NXString stringWithUTF8String:[domain cStr]] retain];
  if (!error->_domain) { [error release]; return nil; }
  error->_code = code;
  return [error autorelease];
}
- (OCString *)domain { return _domain; }
- (long)code { return _code; }
- (void)dealloc { [_domain release]; [super dealloc]; }
@end
