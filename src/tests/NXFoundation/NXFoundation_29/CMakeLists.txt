# SPDX-License-Identifier: MIT-0
add_executable(NXFoundation_29 main.m)
target_link_libraries(NXFoundation_29 PRIVATE FoundationSubscripts)
add_test(NAME NXFoundation_29 COMMAND NXFoundation_29)
