// SPDX-License-Identifier: Apache-2.0 AND MIT-0
// Modified by objc-x64rt.
#include <Foundation/Foundation.h>

int main() {
  [NXThread sleepForTimeInterval:2 * Second];

  // Return success
  return 0;
}
