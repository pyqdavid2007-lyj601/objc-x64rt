// SPDX-License-Identifier: MIT-0
#include <Foundation/Foundation.h>
#include <Block.h>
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

@interface WeakHolder : NXObject {
  __weak NXObject *_delegate;
}
@property(nonatomic, weak) NXObject *delegate;
@end
@implementation WeakHolder
@synthesize delegate = _delegate;
@end

@interface ChildHolder : WeakHolder {
  __weak NXObject *_peer;
}
@property(nonatomic, weak) NXObject *peer;
@end
@implementation ChildHolder
@synthesize peer = _peer;
@end

@interface RootHolder : Object {
@public
  __weak NXObject *peer;
}
@end
@implementation RootHolder
@end

@interface ZoneHolder : NXZone {
@public
  __weak NXObject *peer;
}
@end
@implementation ZoneHolder
@end

static void check_weak_properties(void) {
  NXObject *a = [[NXObject alloc] init];
  NXObject *b = [[NXObject alloc] init];
  ChildHolder *holder = [[ChildHolder alloc] init];
  holder.delegate = a;
  holder.peer = a;
  holder.delegate = b;
  [a release];
  test_assert(holder.peer == nil);
  @autoreleasepool {
    NXObject *live = holder.delegate;
    [b release];
    test_assert(live == b && holder.delegate == live);
  }
  test_assert(holder.delegate == nil);
  [holder release];

  NXObject *target = [[NXObject alloc] init];
  holder = [[ChildHolder alloc] init];
  RootHolder *root = [[RootHolder alloc] init];
  allocations = frees = 0;
  counting = true;
  ZoneHolder *zone = [ZoneHolder zoneWithSize:1024];
  holder.delegate = target;
  holder.peer = target;
  root->peer = target;
  zone->peer = target;
  [holder release];
  [root dealloc];
  [zone dealloc];
  counting = false;
  test_assert(allocations == frees);
  [target release];
}

typedef NXObject *(^WeakReader)(void);
typedef void (^WeakWriter)(NXObject *);

static __attribute__((noinline)) WeakReader make_reader(NXObject *target) {
  __weak NXObject *weak = target;
  WeakReader reader = Block_copy(^{ return weak; });
  weak = nil;
  return reader;
}

static __attribute__((noinline)) WeakReader make_shared_reader(NXObject *target,
                                                              WeakWriter *writer) {
  __block __weak NXObject *shared = target;
  *writer = Block_copy(^(NXObject *next) { shared = next; });
  return Block_copy(^{ return shared; });
}

static void check_weak_captures(void) {
  NXObject *a = [[NXObject alloc] init];
  WeakReader reader = make_reader(a);
  WeakReader alias = Block_copy(reader);
  Block_release(reader);
  @autoreleasepool {
    test_assert(alias() == a);
  }
  [a release];
  test_assert(alias() == nil);
  Block_release(alias);

  a = [[NXObject alloc] init];
  allocations = frees = 0;
  counting = true;
  reader = make_reader(a);
  Block_release(reader);
  counting = false;
  test_assert(allocations == frees);

  WeakWriter writer;
  reader = make_shared_reader(a, &writer);
  @autoreleasepool {
    test_assert(reader() == a);
  }
  NXObject *b = [[NXObject alloc] init];
  writer(b);
  Block_release(writer);
  [a release];
  @autoreleasepool {
    test_assert(reader() == b);
  }
  [b release];
  test_assert(reader() == nil);
  Block_release(reader);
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
    check_weak_properties();
    check_weak_captures();
  }
  [zone release];
  return 0;
}
