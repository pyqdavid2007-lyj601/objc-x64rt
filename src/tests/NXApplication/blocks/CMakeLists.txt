# SPDX-License-Identifier: MIT-0
add_executable(NXApplication_blocks main.m)
target_link_libraries(NXApplication_blocks PRIVATE Application)
if(CMAKE_SYSTEM_NAME STREQUAL "Linux")
    target_compile_definitions(NXApplication_blocks PRIVATE TRACK_BLOCK_ALLOCATIONS)
    target_link_options(NXApplication_blocks PRIVATE
        "LINKER:--wrap=sys_malloc" "LINKER:--wrap=sys_free")
endif()
add_test(NAME NXApplication_blocks COMMAND NXApplication_blocks)
set_tests_properties(NXApplication_blocks PROPERTIES TIMEOUT 10)
