#include <Foundation/Foundation.h>

int main() {
  [NXThread sleepForTimeInterval:2 * Second];

  // Return success
  return 0;
}
