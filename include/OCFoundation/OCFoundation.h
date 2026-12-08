// SPDX-License-Identifier: MIT-0
#pragma once
#include <Foundation/Foundation.h>
#include <CoreFoundation/CoreFoundation.h>

@compatibility_alias OCData NXData;
@compatibility_alias OCString NXString;
@compatibility_alias OCNumber NXNumber;
@compatibility_alias OCArray NXArray;
@compatibility_alias OCDictionary NXMap;
@compatibility_alias OCDate NXDate;

@interface NXData (OCFoundation)
- (size_t)length;
+ (instancetype)dataWithBytes:(const void *)bytes length:(size_t)length;
- (id)copy;
@end

@interface NXString (OCFoundation)
+ (instancetype)stringWithCFStringView:(CFStringView)text;
- (const char *)UTF8String OBJC_RETURNS_INNER_POINTER;
- (CFStringView)CFStringView;
@end

@interface NXConstantString (OCFoundation)
- (const char *)UTF8String OBJC_RETURNS_INNER_POINTER;
- (CFStringView)CFStringView;
@end

@interface NXNumber (OCFoundation)
+ (instancetype)numberWithCFNumber:(CFNumber)value;
@end

@interface NXArray (OCFoundation)
/* Source elements are Objective-C objects. The new collection retains them. */
+ (instancetype)arrayWithCFArray:(const CFArray *)source;
- (id)copy;
@end

@interface NXMap (OCFoundation)
/* String keys are copied; each value must be a retainable Objective-C object. */
+ (instancetype)dictionaryWithCFDictionary:(const CFDictionary *)source;
- (id)copy;
@end

@interface NXDate (OCFoundation)
- (double)timeIntervalSince1970;
- (id)copy;
@end

@interface OCError : NXObject {
@private
  OCString *_domain;
  long _code;
}
+ (instancetype)errorWithDomain:(id<NXConstantStringProtocol>)domain code:(long)code;
- (OCString *)domain;
- (long)code;
@end
