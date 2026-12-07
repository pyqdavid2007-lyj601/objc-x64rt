// SPDX-License-Identifier: Apache-2.0 AND MIT-0
// Modified by objc-x64rt.
#include <Application/Application.h>
#include <tests/tests.h>

@interface TestDelegate : NXObject <ApplicationDelegate, TimerDelegate> {
  NXTimer *_once;
}
@end

@implementation TestDelegate
- (void)applicationDidFinishLaunching:(id)application {
  (void)application;
  NXTimer *cancelled = [NXTimer timerWithInterval:Second repeats:NO];
  [cancelled setDelegate:self];
  [cancelled fire];
  [cancelled invalidate];

  _once = [[NXTimer timerWithInterval:10 * Millisecond repeats:NO] retain];
  [_once setDelegate:self];
}

- (void)timerFired:(id)timer {
  test_assert(timer == _once);
  [[Application sharedApplication] terminateWithExitStatus:37];
}

- (void)dealloc {
  [_once release];
  [super dealloc];
}
@end

int main(void) {
  char *args[] = {"NXFoundation_08", NULL};
  int status = NXApplicationMain(1, args, [TestDelegate class],
                                 NXApplicationCapabilityNone);
  test_assert(status == 37);
  return 0;
}
