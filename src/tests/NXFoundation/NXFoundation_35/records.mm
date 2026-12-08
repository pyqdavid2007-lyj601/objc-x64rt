// SPDX-License-Identifier: MIT-0
#include <OCFoundation/OCFoundation.h>
#include <Block.h>
#include <vector>
#include <cstdlib>
#include <cstring>

extern "C" int process_samples(const int *, size_t);
extern "C" bool aligned_member(const void *);

namespace {
int live, serial, fail_at;
struct alignas(64) Member {
  int token;
  Member() : token(++serial) {
    if (!aligned_member(this)) std::abort();
    if (token == fail_at) throw token;
    ++live;
  }
  Member(const Member &m) : token(m.token) {
    if (!aligned_member(this)) std::abort();
    if (++serial == fail_at) throw serial;
    ++live;
  }
  ~Member() { --live; }
};
struct Owned {
  OCString *strong;
  __weak OCString *weak;
};
}

@interface RecordBase : NXObject {
@public Member first;
}
@end
@implementation RecordBase
@end
@interface Record : RecordBase {
@public Member second, third;
  Owned refs;
}
@end
@implementation Record
@end

extern "C" void exercise_members() {
  __weak OCString *weak;
  @autoreleasepool {
    Record *record = [[Record alloc] init];
    if (live != 3 || record->first.token >= record->second.token) std::abort();
    OCString *value = [OCString stringWithUTF8String:"record"];
    weak = record->refs.weak = record->refs.strong = value;
    value = nil;
    if (!record->refs.weak) std::abort();
    record = nil;
    if (live) std::abort();
  }
  if (weak) std::abort();
  fail_at = serial + 3;
  try {
    __attribute__((objc_precise_lifetime)) Record *record = [[Record alloc] init];
    std::abort();
  } catch (int n) { if (n != fail_at || live) std::abort(); }
  fail_at = 0;
  int (^escaped)();
  {
    Member a;
    escaped = ^{ return a.token; };
  }
  __weak id observed = escaped;
  if (live != 1 || escaped() <= 0) std::abort();
  escaped = nil;
  if (live || observed) std::abort();
  Member a, b;
  auto __unsafe_unretained stack = ^{ return a.token + b.token; };
  fail_at = serial + 2;
  try {
    (void)_Block_copy((__bridge const void *)stack);
    std::abort();
  } catch (int n) { if (n != fail_at || live != 4) std::abort(); }
  fail_at = 0;
}

extern "C" int process_records(CFDictionary *source) {
  OCDictionary<NSString *, OCArray<OCNumber *> *> *records =
      [OCDictionary dictionaryWithCFDictionary:source];
  OCArray<OCNumber *> *numbers = records[@"samples"];
  std::vector<int> samples;
  for (OCNumber *number in numbers) samples.push_back([number int32Value]);
  __weak id literal = @"samples";
  if (!literal) std::abort();
  int bias = 3;
  OCArray *blocks = @[^ { return bias; }];
  int (^read)() = blocks[0];
  if (read() != 3) std::abort();
  OCDictionary *byNumber = @{@2: @"two"};
  if (std::strcmp([byNumber[@2.0] cStr], "two")) std::abort();
  return process_samples(samples.data(), samples.size());
}
