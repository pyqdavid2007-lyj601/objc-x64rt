# SPDX-License-Identifier: MIT-0
add_executable(NXFoundation_25 main.m)
target_link_libraries(NXFoundation_25 PRIVATE Foundation)
add_test(NAME NXFoundation_25 COMMAND NXFoundation_25)
