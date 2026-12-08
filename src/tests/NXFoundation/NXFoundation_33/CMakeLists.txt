# SPDX-License-Identifier: MIT-0
add_library(NXFoundation_33_arc OBJECT client.mm)
target_link_libraries(NXFoundation_33_arc PRIVATE FoundationARC FoundationExceptions)
add_executable(NXFoundation_33 main.m cpp.cpp $<TARGET_OBJECTS:NXFoundation_33_arc>)
target_link_libraries(NXFoundation_33 PRIVATE FoundationExceptions)
add_test(NAME NXFoundation_33 COMMAND NXFoundation_33)
