# SPDX-License-Identifier: MIT-0
add_library(NXFoundation_32_arc OBJECT client.mm)
target_link_libraries(NXFoundation_32_arc PRIVATE FoundationARC)
add_executable(NXFoundation_32 main.m bytes.cpp $<TARGET_OBJECTS:NXFoundation_32_arc>)
target_link_libraries(NXFoundation_32 PRIVATE Foundation)
add_test(NAME NXFoundation_32 COMMAND NXFoundation_32)
