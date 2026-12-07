// SPDX-License-Identifier: MIT-0
#include <Application/Application.h>
#include <Block.h>
#include <string.h>
#include <tests/tests.h>

#ifdef TRACK_BLOCK_ALLOCATIONS
void *__real_sys_malloc(size_t size);
void __real_sys_free(void *ptr);
static bool tracking;
static unsigned allocated, freed;

void *__wrap_sys_malloc(size_t size) {
  void *ptr = __real_sys_malloc(size);
  if (tracking && ptr)
    ++allocated;
  return ptr;
}

void __wrap_sys_free(void *ptr) {
  if (tracking && ptr)
    ++freed;
  __real_sys_free(ptr);
}
#endif

typedef int (^Adder)(int);

static __attribute__((noinline)) Adder make_adder(int base) {
  Adder stack = ^(int value) { return base + value; };
  Adder heap = Block_copy(stack);
  test_assert(heap && heap != stack);
  return heap;
}

static __attribute__((noinline)) Adder make_counter(Adder *reader) {
  __block int count = 1;
  Adder increment = Block_copy(^(int delta) { return count += delta; });
  *reader = Block_copy(^(int ignored) { (void)ignored; return count; });
  count = 7;
  test_assert(increment(1) == 8 && count == 8);
  return increment;
}

static void test_block_storage(void) {
#ifdef TRACK_BLOCK_ALLOCATIONS
  tracking = true;
#endif
  Adder global = ^(int n) { return n + 1; };
  Adder alias = Block_copy(global);
  test_assert(alias == global && alias(2) == 3);
  Block_release(alias);
#ifdef TRACK_BLOCK_ALLOCATIONS
  test_assert(allocated == 0 && freed == 0);
#endif
  Adder heap = make_adder(7);
  alias = Block_copy(heap);
  test_assert(alias == heap);
  Block_release(heap);
  test_assert(alias(5) == 12);
  Block_release(alias);
#ifdef TRACK_BLOCK_ALLOCATIONS
  test_assert(allocated == 1 && freed == 1);
#endif
  Adder reader;
  Adder increment = make_counter(&reader);
  test_assert(increment(4) == 12);
  Block_release(increment);
  test_assert(reader(0) == 12);
  Block_release(reader);
#ifdef TRACK_BLOCK_ALLOCATIONS
  test_assert(allocated == freed);
  tracking = false;
#endif
}

static int destroyed, delivered, repeated;
@interface TrackedString : NXString
@end
@implementation TrackedString
- (void)dealloc {
  ++destroyed;
  [super dealloc];
}
@end

static void test_byref_object(void) {
  TrackedString *owned = [[TrackedString alloc] initWithCString:"shared"];
  __block TrackedString *slot = owned;
  void (^clear)(void) = Block_copy(^{ slot = nil; });
  [owned release];
  test_assert(destroyed == 1); // MRC __block slots do not own their contents.
  clear();
  test_assert(slot == nil);
  Block_release(clear);
}

@interface BlockTimerTests : NXObject <ApplicationDelegate> {
  NXTimer *_once, *_repeat;
}
@end

@implementation BlockTimerTests
- (void)applicationDidFinishLaunching:(id)application {
  test_byref_object();
  destroyed = 0;
  NXAutoreleasePool *pool = [[NXAutoreleasePool alloc] init];
  TrackedString *cancelled = [[TrackedString alloc] initWithCString:"cancel"];
  NXTimer *timer = [NXTimer timerWithInterval:Minute repeats:NO block:^(NXTimer *sender) {
    (void)sender;
    sys_panicf("Cancelled timer ran: %s", [cancelled cStr]);
  }];
  test_assert([timer valid]);
  [timer fire];
  [cancelled release];
  test_assert(destroyed == 0);
  [timer invalidate];
  test_assert(destroyed == 1);

  TrackedString *tick = [[[TrackedString alloc] initWithCString:"tick"] autorelease];
  _repeat = [[NXTimer timerWithInterval:Minute repeats:YES block:^(NXTimer *sender) {
    if (++repeated == 2)
      [sender invalidate];
    test_assert(destroyed == 1 && strcmp([tick cStr], "tick") == 0);
  }] retain];
  [_repeat fire];
  [_repeat fire];
  [_repeat fire]; // Already queued when the second invocation cancels.

  // Capture a stack Block which itself captures an autoreleased object.
  TrackedString *word = [[[TrackedString alloc] initWithCString:"timer"] autorelease];
  int (^length)(void) = ^{ return (int)[word length]; };
  _once = [[NXTimer timerWithInterval:10 * Millisecond repeats:NO block:^(NXTimer *sender) {
    test_assert(![sender valid]);
    test_assert(length() == 5 && destroyed == 2);
    ++delivered;
    [application terminateWithExitStatus:37];
  }] retain];
  test_assert([_once valid]);
  [pool release];
  test_assert(destroyed == 1);
}

- (void)dealloc {
  test_assert(destroyed == 3);
  [_repeat release];
  [_once release];
  [super dealloc];
}
@end

int main(void) {
  test_block_storage();
  char *args[] = {"NXApplication_blocks", NULL};
  int status = NXApplicationMain(1, args, [BlockTimerTests class], NXApplicationCapabilityNone);
  test_assert(status == 37 && delivered == 1 && repeated == 2);
  return 0;
}
