// SPDX-License-Identifier: MIT-0
#include <Foundation/Foundation.h>
#include <tests/tests.h>
#include <string.h>

typedef int (^Callback)(void);
@interface Holder : NXObject {
  NXObject *_owned;
  NXString *_text;
  Callback _callback;
  int _count;
}
@property(nonatomic, retain) NXObject *owned;
@property(nonatomic, copy) NXString *text;
@property(nonatomic, copy) Callback callback;
@property(nonatomic, assign) int count;
@end

@implementation Holder
@synthesize owned = _owned, text = _text, callback = _callback, count = _count;
- (void)dealloc {
  self.owned = nil;
  self.text = nil;
  self.callback = 0;
  [super dealloc];
}
@end

static void set_callback(Holder *holder, int value) {
  holder.callback = ^{ return value; };
}

static void check_properties(void) {
  Holder *holder = [[Holder alloc] init];
  test_assert(holder.owned == nil && holder.count == 0);
  NXObject *target = [[NXObject alloc] init];
  NXWeakReference *weak = [target weakReference];
  holder.owned = target;
  [target release];
  holder.owned = holder.owned;
  test_assert([weak object] == holder.owned && holder.owned != nil);
  holder.owned = holder;
  test_assert([weak object] == nil);
  holder.owned = nil;
  holder.count = 42;
  NXString *source = [NXString stringWithCString:"first"];
  holder.text = source;
  [source appendCString:" changed"];
  test_assert(strcmp([holder.text cStr], "first") == 0);
  set_callback(holder, 17);
  test_assert(holder.callback() == 17 && holder.count == 42);
  [holder release];
}

static void check_pools(void) {
  NXAutoreleasePool *outer = [NXAutoreleasePool currentPool];
  NXObject *owned = [[NXObject alloc] init];
  NXWeakReference *weak = [owned weakReference];
  @autoreleasepool {
    NXAutoreleasePool *middle = [NXAutoreleasePool currentPool];
    test_assert(middle && middle != outer);
    [[owned retain] autorelease];
    @autoreleasepool {
      for (unsigned i = 0; i < 40; ++i)
        [[owned retain] autorelease];
      test_assert([owned weakReference] == weak);
    }
    test_assert([NXAutoreleasePool currentPool] == middle && [weak object] == owned);
    [owned release];
  }
  test_assert([NXAutoreleasePool currentPool] == outer && [weak object] == nil);
  NXZone *other = [NXZone zoneWithSize:1024];
  NXWeakReference *zoneRef = [other weakReference];
  [other dealloc];
  test_assert([zoneRef object] == nil);
}

static void check_collections(void) {
  NXArray *array = @[@42, @(-2L), @(UINT64_MAX)];
  test_assert([[array objectAtIndexedSubscript:0] int32Value] == 42);
  test_assert([[array objectAtIndex:1] int64Value] == -2);
  test_assert([[array objectAtIndex:2] unsignedInt64Value] == UINT64_MAX);
  [array setObject:@3 atIndexedSubscript:1];
  [array setObject:@4 atIndexedSubscript:3];
  unsigned index = 0;
  for (id value in array) {
    test_assert(value == [array objectAtIndex:index]);
    ++index;
  }
  test_assert(index == 4);
  NXMap *map = @{@"array": array, @"other": @7};
  test_assert([map objectForKeyedSubscript:@"array"] == array);
  [map setObject:nil forKeyedSubscript:@"other"];
  for (unsigned i = 0; i < 35; ++i) {
    NXString *key = [NXString stringWithFormat:@"k%u", i];
    [map setObject:@(i) forKeyedSubscript:key];
  }
  uint64_t seen = 0;
  unsigned keys = 0;
  for (id key in map) {
    id value = [map objectForKey:key];
    if (value != array) {
      unsigned n = [value unsignedInt32Value];
      test_assert(n < 35 && !(seen & (UINT64_C(1) << n)));
      seen |= UINT64_C(1) << n;
    }
    ++keys;
  }
  test_assert(keys == 36 && seen == (UINT64_C(1) << 35) - 1);
  for (id unused in @[]) { (void)unused; test_assert(NO); }
  for (id unused in @{}) { (void)unused; test_assert(NO); }
}

int main(void) {
  NXZone *zone = [NXZone zoneWithSize:8192];
  size_t baseline = [zone bytesUsed];
  @autoreleasepool {
    check_pools();
    check_properties();
    check_collections();
    test_assert([NXNull nullValue] && [@((BOOL)YES) boolValue]);
  }
  test_assert([NXAutoreleasePool currentPool] == nil && [zone bytesUsed] == baseline);
  @autoreleasepool {
    test_assert([@0 int32Value] == 0);
    test_assert([[NXNull nullValue] isKindOfClass:[NXNull class]] && [@((BOOL)YES) boolValue]);
  }
  [zone release];
  return 0;
}
