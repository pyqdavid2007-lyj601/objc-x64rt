# SPDX-License-Identifier: MIT-0
add_executable(NXFoundation_28 main.m)
target_link_libraries(NXFoundation_28 PRIVATE Foundation)
add_test(NAME NXFoundation_28 COMMAND NXFoundation_28)
set_tests_properties(NXFoundation_28 PROPERTIES TIMEOUT 15)
