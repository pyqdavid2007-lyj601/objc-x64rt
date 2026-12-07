// SPDX-License-Identifier: MIT-0
#include "base.h"
#include <tests/tests.h>
#include <string.h>

@interface DispatchChild : DispatchBase
@end
@interface DispatchChild (Messages)
- (long)categoryValue;
- (long)timesTwo:(long)n;
+ (long)classAnswer;
- (Triple)relay:(long)n;
@end

static DispatchBase *delegate;
static long twice(id self OBJC_UNUSED, SEL cmd OBJC_UNUSED, long n) { return 2 * n; }
static long answer(id self OBJC_UNUSED, SEL cmd OBJC_UNUSED) { return 42; }
static BOOL equal(id self OBJC_UNUSED, SEL cmd OBJC_UNUSED, id other OBJC_UNUSED) {
  return YES;
}
static Triple relay(id self OBJC_UNUSED, SEL cmd OBJC_UNUSED, long n) { return [delegate triple:n]; }

@implementation DispatchChild
+ (void)load {
  test_assert(self == objc_lookupClass("DispatchChild") && load_order == 1);
  load_order = 2;
}
+ (void)initialize {
  test_assert([self class] == objc_lookupClass("DispatchChild") && init_order == 1);
  init_order = 2;
}
+ (BOOL)resolveInstanceMethod:(SEL)selector {
  if (sel_isEqual(selector, @selector(timesTwo:)))
    return class_addMethod(self, selector, (IMP)twice, "q@:q");
  return [super resolveInstanceMethod:selector];
}
+ (BOOL)resolveClassMethod:(SEL)selector {
  return sel_isEqual(selector, @selector(classAnswer)) &&
         class_addMethod(object_getClass(self), selector, (IMP)answer, "q@:");
}
- (IMP)forwardingImplementationForSelector:(SEL)selector {
  return sel_isEqual(selector, @selector(relay:)) ? (IMP)relay : NULL;
}
- (long)value { return [super value] + 1; }
- (long)rank { return [super rank] + 1; }
- (void *)pointer { return [super pointer]; }
- (double)fraction { return [super fraction] + 1; }
- (long double)extended { return [super extended] + 1; }
- (Pair)pair {
  Pair p = [super pair];
  ++p.y;
  return p;
}
- (Triple)triple:(long)n {
  Triple t = [super triple:n];
  ++t.c;
  return t;
}
@end

@implementation DispatchChild (LoadProbe)
+ (void)load {
  test_assert(self == objc_lookupClass("DispatchChild") && load_order == 2);
  load_order = 3;
}
- (long)categoryValue { return 31; }
@end

static void check_abi(DispatchBase *receiver, long value, double fraction,
                      long double extended, Pair pair, Triple triple) {
  test_assert([receiver value] == value);
  test_assert([receiver pointer] == (void *)receiver);
  test_assert([receiver fraction] == fraction && [receiver extended] == extended);
  Pair p = [receiver pair];
  test_assert(p.x == pair.x && p.y == pair.y);
  Triple t = [receiver triple:4];
  test_assert(t.a == triple.a && t.b == triple.b && t.c == triple.c);
}

int main(void) {
  test_assert(load_order == 3 && init_order == 0);
  NXZone *zone = [NXZone zoneWithSize:4096];
  DispatchChild *child = [[DispatchChild alloc] init];
  delegate = [[DispatchBase alloc] init];
  test_assert(init_order == 2);
  child.value = 8;
  check_abi(delegate, 0, 3.25, 2.75L, (Pair){1.5, 7}, (Triple){4, 5, 6});
  check_abi(child, 9, 4.25, 3.75L, (Pair){1.5, 8}, (Triple){4, 5, 7});
  DispatchBase *volatile empty = nil;
  check_abi(empty, 0, 0, 0, (Pair){0}, (Triple){0});

  Class cls = [DispatchChild class];
  SEL value = value_selector();
  test_assert(sel_isEqual(value, @selector(value)));
  test_assert(sel_isEqual(value, sel_registerName("value")));
  Method method = class_getInstanceMethod(cls, value);
  test_assert(sel_isEqual(method_getName(method), value));
  test_assert(method_getTypeEncoding(method)[0] == 'q');
  Ivar ivar = class_getInstanceVariable(cls, "_value");
  test_assert(strcmp(ivar_getName(ivar), "_value") == 0 &&
              strcmp(ivar_getTypeEncoding(ivar), "q") == 0);
  test_assert(*(long *)((char *)child + ivar_getOffset(ivar)) == 8);
  test_assert(strcmp(property_getName(class_getProperty(cls, "value")), "value") == 0);
  test_assert([child categoryValue] == 31 && [child timesTwo:13] == 26);
  test_assert([child rank] == 8 && [delegate rank] == 7);
  test_assert([DispatchChild classAnswer] == 42);
  test_assert(method_getImplementation(class_getClassMethod(cls, @selector(classAnswer))) ==
              (IMP)answer);
  Triple t = [child relay:9];
  test_assert(t.a == 9 && t.b == 10 && t.c == 11);

  IMP old = method_getImplementation(method);
  test_assert(class_replaceMethod(cls, value, (IMP)answer, "q@:") == old);
  test_assert([child value] == 42 && [delegate value] == 0);
  test_assert(method_getImplementation(method) == (IMP)answer);
  SEL inherited = @selector(isEqual:);
  test_assert(class_replaceMethod(cls, inherited, (IMP)equal, "B@:@") == NULL);
  test_assert(!class_addMethod(cls, inherited, (IMP)equal, "B@:@"));
  test_assert([child isEqual:delegate] && ![delegate isEqual:child]);
  [delegate release];
  [child release];
  [zone release];
  return 0;
}
