# SPDX-License-Identifier: MIT-0
add_library(NXFoundation_30_mrc OBJECT main.m)
target_link_libraries(NXFoundation_30_mrc PRIVATE Foundation)
add_executable(NXFoundation_30 client.m box.m $<TARGET_OBJECTS:NXFoundation_30_mrc>)
target_link_libraries(NXFoundation_30 PRIVATE FoundationARC)
add_test(NAME NXFoundation_30 COMMAND NXFoundation_30)
