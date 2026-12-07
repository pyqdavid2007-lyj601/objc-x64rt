// SPDX-License-Identifier: MIT-0
#include "ownership.h"
#include "box.h"
#include <tests/tests.h>

static unsigned destroyed;
@interface ARCProbeObject : NXNumber
@end
@implementation ARCProbeObject
- (int32_t)int32Value {
  test_assert(sel_isEqual(_cmd, sel_registerName("int32Value")));
  return -4711;
}
- (void)dealloc {
  ++destroyed;
  [super dealloc];
}
@end

static void check_arc_subclass(void) {
  unsigned before = destroyed;
  ARCProbeObject *value = [[ARCProbeObject alloc] init];
  ARCOffsetBox *box = [[ARCOffsetBox alloc] initWithNumber:value bias:4];
  [value release];
  [box setOffset:3];
  test_assert(destroyed == before && arc_number_value(box) == -4704);

  Class base = [ARCNumberBox class];
  Class child = [ARCOffsetBox class];
  test_assert(class_getSuperclass(child) == base);
  test_assert(ivar_getOffset(class_getInstanceVariable(base, "_number")) ==
              (ptrdiff_t)class_getInstanceSize([NXNumber class]));
  test_assert(ivar_getOffset(class_getInstanceVariable(child, "_offset")) ==
              ivar_getOffset(class_getInstanceVariable(base, "_bias")) + 1);
  test_assert(class_getInstanceSize(child) == class_getInstanceSize(base));

  ARCProbeObject *observer = [[ARCProbeObject alloc] init];
  [box observe:observer];
  [box captureWeakly:observer];
  test_assert([box observes:observer] && [box capturedValue] == -4711);
  [observer release];
  test_assert(destroyed == before + 1 && [box observes:nil] && [box capturedValue] == 0);

  ARCProbeObject *captured = [[ARCProbeObject alloc] init];
  [box captureStrongly:captured];
  [captured release];
  test_assert(destroyed == before + 1 && [box capturedValue] == -4711);
  [box release];
  test_assert(destroyed == before + 3);
}

int main(void) {
  NXZone *zone = [NXZone zoneWithSize:4096];
  ARCProbeObject *first = [[ARCProbeObject alloc] init];
  arc_hold(first);
  [first release];
  test_assert(destroyed == 0);
  test_assert(arc_number_value(first) == -4711);
  test_assert(arc_number_value(nil) == 0);

  NXObject *second = [[ARCProbeObject alloc] init];
  arc_hold(second);
  test_assert(destroyed == 1);
  [second release];
  NXObject *returned = arc_take();
  test_assert(returned == second && destroyed == 1);
  test_assert(arc_take() == nil);
  [returned release];
  test_assert(destroyed == 2);

  size_t baseline = [zone bytesUsed];
  NXNumber *number;
  @autoreleasepool {
    number = arc_make_number(314159);
  }
  test_assert(arc_number_value(number) == 314159);
  [number release];
  check_arc_subclass();
  unsigned before = destroyed;
  @autoreleasepool {
    ARCProbeObject *value = [[ARCProbeObject alloc] init];
    ARCReader reader = arc_reader(value);
    [value release];
    test_assert(reader() == -4711 && destroyed == before);
    test_assert(arc_identity(value) == value);
    test_assert(arc_identity((id)[NXNumber class]) == (id)[NXNumber class]);
    test_assert(arc_scoped_value() == 85);
  }
  test_assert(destroyed == before + 1);
  test_assert([zone bytesUsed] == baseline);
  [zone release];
  return 0;
}
