// SPDX-License-Identifier: Apache-2.0 AND MIT-0
// Modified by objc-x64rt.
#include "Application+Private.h"
#include <Application/Application.h>
#include <Block.h>
#include <runtime-sys/sys.h>

///////////////////////////////////////////////////////////////////////////////
// CALLBACK

static char delivering_block;

#ifdef __BLOCKS__
static void deliver_block(void **slot, NXTimer *sender, BOOL repeats) {
  // Transfer the timer's reference to this invocation. Invalidation can clear
  // the slot while the callback runs, including from inside the callback.
  void *value = __atomic_load_n(slot, __ATOMIC_ACQUIRE);
  if (!value || value == &delivering_block ||
      !__atomic_compare_exchange_n(slot, &value, repeats ? &delivering_block : NULL,
                                   false, __ATOMIC_ACQ_REL, __ATOMIC_ACQUIRE))
    return;

  void (^block)(NXTimer *) = value;
  block(sender);
  void *expected = &delivering_block;
  if (!repeats || !__atomic_compare_exchange_n(slot, &expected, value, false,
                                               __ATOMIC_RELEASE, __ATOMIC_RELAXED))
    Block_release(block);
}
#endif

static void _timer_callback(sys_timer_t *timer) {
  objc_assert(timer);
  if (!sys_timer_valid(timer)) {
    return;
  }

  NXTimer *sender = [(NXTimer *)timer->userdata retain];
  BOOL once = ![sender repeats];
  if (once) {
    sys_timer_finalize(timer);
  }
  if (!_app_enqueue_timer(sender)) {
    if (once) {
      [sender invalidate];
    }
    [sender release];
  }
}

///////////////////////////////////////////////////////////////////////////////
// LIFECYCLE

@implementation NXTimer

/**
 * @brief Initializes an invalid timer.
 */
- (id)init {
  self = [super init];
  if (self == nil) {
    return nil;
  }

  // Initialize the timer with default values
  _timer = (sys_timer_t){0};
  _delegate = nil;
  _block = NULL;
  _repeats = NO;
  _interval = 0;

  // Return success
  return self;
}

/**
 * @brief Initializes a timer with the specified time interval and repeat
 * behaviour.
 */
- (id)initWithInterval:(NXTimeInterval)interval repeats:(BOOL)repeats {
  self = [self init];
  if (self == nil) {
    return nil;
  }

  // Validate interval
  if (interval <= 0) {
    [self release];
    return nil;
  }

  // Initialize the timer with the specified interval and repeat flag
  int32_t ms = NXTimeIntervalMilliseconds(interval);
  _timer = sys_timer_init(ms, self, _timer_callback);
  _repeats = repeats;
  _interval = interval;

  // Return success
  return self;
}

/**
 * @brief Creates a new timer with the specified time interval and repeat
 * behaviour.
 */
+ (NXTimer *)timerWithInterval:(NXTimeInterval)interval repeats:(BOOL)repeats {
  return [[[self alloc] initWithInterval:interval repeats:repeats] autorelease];
}

#ifdef __BLOCKS__
+ (NXTimer *)timerWithInterval:(NXTimeInterval)interval repeats:(BOOL)repeats
                        block:(void (^)(NXTimer *))block {
  if (!block)
    return nil;
  NXTimer *timer = [[self alloc] initWithInterval:interval repeats:repeats];
  if (!timer)
    return nil;
  timer->_block = _Block_copy(block);
  if (!timer->_block || !sys_timer_start(&timer->_timer)) {
    [timer release];
    return nil;
  }
  return [timer autorelease];
}
#endif

/**
 * @brief Deallocates the timer
 */
- (void)dealloc {
  [self invalidate];
  [super dealloc];
}

///////////////////////////////////////////////////////////////////////////////
// PROPERTIES

/**
 * @brief Gets the current timer delegate.
 */
- (id<TimerDelegate>)delegate {
  @synchronized(self) {
    return _delegate;
  }
}

/**
 * @brief Sets the application delegate.
 */
- (void)setDelegate:(id<TimerDelegate>)delegate {
  @synchronized(self) {
    if (_delegate == delegate) {
      return; // No change
    }
    if (_delegate == nil && delegate != nil &&
        !__atomic_load_n(&_block, __ATOMIC_ACQUIRE)) {
      // Start the timer if it was not running
      if (sys_timer_start(&_timer) == false) {
        NXLog(@"Failed to start timer");
      }
      sys_assert(sys_timer_valid(&_timer));
    }

    // Set the new delegate
    _delegate = delegate;
  }
}

/**
 * @brief Checks if the timer is still valid and active.
 */
- (BOOL)valid {
  @synchronized(self) {
    if (sys_timer_valid(&_timer) == false) {
      return NO; // Timer is not valid
    }
    return _delegate != nil || __atomic_load_n(&_block, __ATOMIC_ACQUIRE) != NULL;
  }
}

/**
 * @brief Gets the timer's configured time interval.
 */
- (NXTimeInterval)interval {
  return _interval;
}

/**
 * @brief Returns whether the timer is set to repeat.
 */
- (BOOL)repeats {
  return _repeats;
}

///////////////////////////////////////////////////////////////////////////////
// INSTANCE METHODS

/**
 * @brief Manually fires the timer.
 * @return YES if the timer was successfully fired, NO otherwise.
 *
 * This method immediately triggers the timer's firing behavior, calling the
 * delegate's timer callback method. For repeating timers, this does not
 * affect the regular firing schedule.
 */
- (BOOL)fire {
  _timer_callback(&_timer);
  return YES;
}

/**
 * @brief Invalidates and stops the timer.
 *
 * Once a timer is invalidated, it cannot be reused and will no longer fire.
 * This method should be called to clean up timers that are no longer needed
 * to prevent memory leaks and unwanted timer callbacks.
 */
- (void)invalidate {
  @synchronized(self) {
    if (sys_timer_valid(&_timer)) {
      sys_timer_finalize(&_timer);
    }
    _delegate = nil; // Clear the delegate
    void *block = __atomic_exchange_n(&_block, NULL, __ATOMIC_ACQ_REL);
    if (block && block != &delivering_block)
      _Block_release(block);
  }
}

/**
 * @brief Manually fires the timer.
 */
- (void)timerFired {
  id<TimerDelegate> delegate = _delegate;
  if (!_repeats) {
    _delegate = nil;
  }
  if (delegate && class_respondsToSelector(object_getClass(delegate),
                                            @selector(timerFired:))) {
    [delegate timerFired:self];
  }
#ifdef __BLOCKS__
  deliver_block(&_block, self, _repeats);
#endif
}

@end
