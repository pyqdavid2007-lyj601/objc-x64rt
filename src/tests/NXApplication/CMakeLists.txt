# SPDX-License-Identifier: Apache-2.0 AND MIT-0
# Modified by objc-x64rt.

# Application tests
add_subdirectory(NXApplication_01)
if(CMAKE_OBJC_COMPILER_ID MATCHES "Clang")
    add_subdirectory(blocks)
endif()
