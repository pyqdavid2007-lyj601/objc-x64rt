# SPDX-License-Identifier: MIT-0
add_executable(NXFoundation_27 main.m base.m)
target_link_libraries(NXFoundation_27 PRIVATE Foundation)
add_test(NAME NXFoundation_27 COMMAND NXFoundation_27)
