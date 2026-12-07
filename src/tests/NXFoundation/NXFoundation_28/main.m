// SPDX-License-Identifier: MIT-0
#include <Foundation/Foundation.h>
#include <tests/tests.h>

static unsigned attempting, entered, initializing, challenger, finished;
static unsigned main_drops, worker_drops, initialized;
static int protected_value;

static void signal_flag(unsigned *flag) { __atomic_store_n(flag, 1, __ATOMIC_RELEASE); }
static unsigned read_flag(unsigned *flag) { return __atomic_load_n(flag, __ATOMIC_ACQUIRE); }
static void wait_for(unsigned *flag) {
  while (!read_flag(flag))
    sys_thread_yield();
}

@interface PoolToken : NXObject {
@public
  unsigned *drops;
}
@end
@implementation PoolToken
- (void)dealloc {
  ++*drops;
  [super dealloc];
}
@end

static void enqueue_token(unsigned *drops) {
  PoolToken *token = [[PoolToken alloc] init];
  token->drops = drops;
  [token autorelease];
}

@interface InitRace : NXObject
+ (BOOL)ready;
@end
@implementation InitRace
+ (void)initialize {
  signal_flag(&initializing);
  wait_for(&challenger);
  sys_thread_yield();
  ++initialized;
}
+ (BOOL)ready { return initialized == 1; }
@end

static void worker(void *object) {
  test_assert([NXAutoreleasePool currentPool] == nil);
  @autoreleasepool {
    id pool = [NXAutoreleasePool currentPool];
    enqueue_token(&worker_drops);
    @autoreleasepool {
      test_assert([NXAutoreleasePool currentPool] != pool);
      enqueue_token(&worker_drops);
    }
    test_assert(worker_drops == 1 && [NXAutoreleasePool currentPool] == pool);
    signal_flag(&attempting);
    @synchronized((id)object) {
      test_assert(protected_value == 42);
      signal_flag(&entered);
    }
    test_assert([InitRace ready]);
  }
  test_assert(worker_drops == 2 && [NXAutoreleasePool currentPool] == nil);
  signal_flag(&finished);
}

int main(void) {
  NXZone *zone = [NXZone zoneWithSize:8192];
  NXObject *lock = [[NXObject alloc] init];
  @autoreleasepool {
    id pool = [NXAutoreleasePool currentPool];
    enqueue_token(&main_drops);
    @synchronized(lock) {
      @synchronized(lock) {
        test_assert(sys_thread_create(worker, lock));
        wait_for(&attempting);
      }
      sys_thread_yield();
      test_assert(!read_flag(&entered) && [NXAutoreleasePool currentPool] == pool);
      protected_value = 42;
    }
    wait_for(&initializing);
    signal_flag(&challenger);
    test_assert([InitRace ready]);
    wait_for(&finished);
    test_assert(main_drops == 0 && [NXAutoreleasePool currentPool] == pool);
  }
  test_assert(main_drops == 1 && [NXAutoreleasePool currentPool] == nil);
  [lock release];
  [zone release];
  return 0;
}
