// SPDX-License-Identifier: MIT-0
#include <Foundation/Foundation.h>
#include <tests/tests.h>

static unsigned destroyed;
@interface WeakTarget : NXObject
@end
@implementation WeakTarget
- (void)dealloc {
  __weak NXObject *late = self;
  test_assert(late == nil);
  ++destroyed;
  [super dealloc];
}
@end

static bool counting;
static unsigned allocations, frees;
void *__real_sys_malloc(size_t);
void __real_sys_free(void *);

void *__wrap_sys_malloc(size_t size) {
  void *ptr = __real_sys_malloc(size);
  if (counting && ptr)
    ++allocations;
  return ptr;
}

void __wrap_sys_free(void *ptr) {
  if (counting && ptr)
    ++frees;
  __real_sys_free(ptr);
}

static void check_retarget(void) {
  WeakTarget *a = [[WeakTarget alloc] init];
  WeakTarget *b = [[WeakTarget alloc] init];
  __weak NXObject *first = a;
  __weak NXObject *copy = first;
  first = b;
  [a release];
  test_assert(copy == nil && destroyed == 1);
  @autoreleasepool {
    NXObject *borrowed = first;
    [b release];
    test_assert(borrowed == b && destroyed == 1);
  }
  test_assert(destroyed == 2 && first == nil);
}

static void check_scope_exit(void) {
  NXObject *target = [[WeakTarget alloc] init];
  counting = true;
  {
    __weak NXObject *local = nil;
    local = target;
    __weak NXObject *other = local;
    local = nil;
    test_assert(local == nil);
    (void)&other;
    test_assert(allocations > frees);
  }
  counting = false;
  test_assert(allocations > 0 && allocations == frees);
  [target release];
  test_assert(destroyed == 3);
}

int main(void) {
  NXZone *zone = [NXZone zoneWithSize:4096];
  @autoreleasepool {
    check_retarget();
    check_scope_exit();
    NXObject *target = [[WeakTarget alloc] init];
    __weak NXObject *ref = target;
    @autoreleasepool {
      for (unsigned i = 0; i < 65536; ++i)
        test_assert(ref == target);
      [target release];
      test_assert(destroyed == 3);
    }
    test_assert(ref == nil && destroyed == 4);
    NXZone *other = [NXZone zoneWithSize:1024];
    __weak NXObject *zoneRef = other;
    [other dealloc];
    test_assert(zoneRef == nil);
  }
  [zone release];
  return 0;
}
