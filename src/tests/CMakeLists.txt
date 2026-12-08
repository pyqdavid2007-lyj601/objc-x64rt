# SPDX-License-Identifier: Apache-2.0 AND MIT-0
# Modified by objc-x64rt.

# add include directories
include_directories(
    ${CMAKE_CURRENT_SOURCE_DIR}/../../include
    ${CMAKE_CURRENT_SOURCE_DIR}/../../include/runtime-${RUNTIME}
)

# Runtime System Tests
include(sys/runtime-sys.cmake)
include(objc/runtime-objc.cmake)
include(fs/runtime-fs.cmake)
include(hw/runtime-hw.cmake)
include(drivers/drivers.cmake)

add_subdirectory(NXFoundation)
add_executable(CFData_01 CoreFoundation/data.c)
target_link_libraries(CFData_01 PRIVATE CoreFoundation)
add_test(NAME CFData_01 COMMAND CFData_01)
add_subdirectory(NXApplication)
#include(runtime-pix.cmake)
