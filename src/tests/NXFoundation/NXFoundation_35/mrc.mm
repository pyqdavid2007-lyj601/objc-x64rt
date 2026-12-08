// SPDX-License-Identifier: MIT-0
#include <OCFoundation/OCFoundation.h>
#include <thread>
#include <cstdlib>

struct Dimensions { long width, height, depth; };
struct Value {
  int n = 0, mirror = 0;
  Value() = default;
  Value(const Value &other) : n(other.n), mirror(other.mirror) {}
  Value &operator=(const Value &other) {
    n = other.n;
    std::this_thread::yield();
    mirror = other.mirror;
    return *this;
  }
};
@interface SampleProperties : NXObject {
  OCString *_label;
  Dimensions _dimensions;
  Value _value;
}
@property(copy) OCString *label;
@property Dimensions dimensions;
@property Value value;
@end
@implementation SampleProperties
@synthesize label = _label, dimensions = _dimensions, value = _value;
- (void)dealloc { [_label release]; [super dealloc]; }
@end

extern "C" int check_mrc_properties() {
  SampleProperties *sample = [[SampleProperties alloc] init];
  OCString *text = [OCString stringWithUTF8String:"x"];
  sample.label = text;
  [text appendCString:"y"];
  sample.dimensions = {2,3,4};
  Value v;
  v.n = v.mirror = 36;
  sample.value = v;
  std::thread writer([sample] {
    @autoreleasepool {
      Value next;
      for (int i = 1; i <= 8; ++i) {
        next.n = next.mirror = i;
        sample.value = next;
        sample.label = [OCString stringWithUTF8String:"w"];
      }
    }
  });
  for (int i = 0; i < 8; ++i) {
    auto snapshot = sample.value;
    if (snapshot.n != snapshot.mirror || sample.label.length != 1) std::abort();
    std::this_thread::yield();
  }
  writer.join();
  sample.value = v;
  auto d = sample.dimensions;
  int result = sample.value.n + d.width + d.depth;
  if ([sample.label length] != 1) result = -1;
  [sample release];
  return result;
}

@interface CopyProbe : NXObject {
@public bool rejectRetain;
}
@end
@implementation CopyProbe
- (id)retain { if (rejectRetain) throw 73; return [super retain]; }
@end

extern "C" void check_collection_rollback() {
  CopyProbe *probe = [[CopyProbe alloc] init];
  OCArray *array = @[probe];
  OCDictionary *map = @{@1: probe};
  probe->rejectRetain = true;
  try { [[array copy] release]; std::abort(); }
  catch (int n) { if (n != 73) std::abort(); }
  try { [[map copy] release]; std::abort(); }
  catch (int n) { if (n != 73) std::abort(); }
  try { [map setObject:probe forKey:@2]; std::abort(); }
  catch (int n) { if (n != 73) std::abort(); }
  if (array.count != 1 || map.count != 1 || map[@1] != probe || map[@2]) std::abort();
  probe->rejectRetain = false;
  [probe release];
}
