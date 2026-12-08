// SPDX-License-Identifier: MIT-0
#include <Foundation/Foundation.h>
#include <tests/tests.h>
#include <stdio.h>

struct Result { double x, y, z; };
@interface SampleTarget : NXObject
- (struct Result)point:(double)x y:(double)y;
- (double)sum:(double)x b:(double)b c:(double)c d:(double)d e:(double)e
            f:(double)f g:(double)g h:(double)h i:(double)i;
@end
@implementation SampleTarget
- (struct Result)point:(double)x y:(double)y { return (struct Result){x,y,x+y}; }
- (double)sum:(double)x b:(double)b c:(double)c d:(double)d e:(double)e
            f:(double)f g:(double)g h:(double)h i:(double)i { return x+b+c+d+e+f+g+h+i; }
@end
@protocol SampleProxyProtocol
@end
@interface SampleProxy : NXObject {
@public SampleTarget *target;
}
@end
@implementation SampleProxy
- (id)forwardingTargetForSelector:(SEL)selector { return target; }
@end
@interface SampleProxy (Records) <SampleProxyProtocol>
@end
@implementation SampleProxy (Records)
@end

static id identity(id self, SEL selector) { return self; }
static id nothing(id self, SEL selector) { return nil; }

void exercise_runtime(void) {
  SampleTarget *target = [[SampleTarget alloc] init];
  SampleProxy *proxy = [[SampleProxy alloc] init];
  proxy->target = target;
  test_assert([proxy conformsTo:@protocol(SampleProxyProtocol)]);
  struct Result point = [(id)proxy point:3.5 y:2.5];
  test_assert(point.z == 6 && [(id)proxy sum:1 b:2 c:3 d:4 e:5 f:6 g:7 h:8 i:9] == 45);
  [proxy release];
  [target release];
  Class classes[40];
  for (unsigned i = 0; i < 40; ++i) {
    char name[32];
    snprintf(name, sizeof(name), "Record_%u", i);
    classes[i] = objc_allocateClassPair([NXObject class], name, 0);
    test_assert(classes[i] && class_addIvar(classes[i], "field", sizeof(long), 3, "l"));
    test_assert(class_addMethod(classes[i], @selector(identity), (IMP)identity, "@@:"));
    test_assert(class_addMethod(classes[i], @selector(nothing), (IMP)nothing, "@@:"));
    objc_registerClassPair(classes[i]);
  }
  unsigned count = 0;
  Class *registered = objc_copyClassList(&count);
  test_assert(registered && count > 40);
  sys_free(registered);
  id receiver = [[classes[0] alloc] init];
  double offset = 1.5;
  IMP pointMethod = imp_implementationWithBlock(^(id object, double x, double y) {
    test_assert(object == receiver);
    return (struct Result){x, y, x + y + offset};
  });
  test_assert(imp_getBlock(pointMethod) && class_addMethod(classes[0], @selector(point:y:), pointMethod, "{Result=ddd}@:dd"));
  test_assert([receiver point:3 y:4].z == 8.5);
  Method *methods = class_copyMethodList(classes[0], &count);
  test_assert(count == 3);
  method_exchangeImplementations(class_getInstanceMethod(classes[0], @selector(identity)),
                                 class_getInstanceMethod(classes[0], @selector(nothing)));
  test_assert(method_getImplementation(class_getInstanceMethod(classes[0], @selector(nothing))) == (IMP)identity);
  sys_free(methods);
  objc_setAssociatedObject(receiver, classes, @42, OBJC_ASSOCIATION_RETAIN);
  test_assert([objc_getAssociatedObject(receiver, classes) int32Value] == 42);
  [receiver release];
  class_replaceMethod(classes[0], @selector(point:y:), method_getImplementation(
      class_getInstanceMethod([SampleTarget class], @selector(point:y:))), "{Result=ddd}@:dd");
  test_assert(imp_removeBlock(pointMethod));
  for (unsigned i = 0; i < 40; ++i) objc_disposeClassPair(classes[i]);
}
