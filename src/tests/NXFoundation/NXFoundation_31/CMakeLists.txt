# SPDX-License-Identifier: MIT-0
add_library(NXFoundation_31_arc OBJECT client.m)
target_link_libraries(NXFoundation_31_arc PRIVATE FoundationARC FoundationExceptions)
add_executable(NXFoundation_31 main.m $<TARGET_OBJECTS:NXFoundation_31_arc>)
target_link_libraries(NXFoundation_31 PRIVATE FoundationExceptions)
add_test(NAME NXFoundation_31 COMMAND NXFoundation_31)
