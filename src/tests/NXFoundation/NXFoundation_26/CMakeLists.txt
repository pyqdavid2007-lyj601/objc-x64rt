# SPDX-License-Identifier: MIT-0
add_executable(NXFoundation_26 main.m)
target_link_libraries(NXFoundation_26 PRIVATE FoundationWeakLocals)
target_link_options(NXFoundation_26 PRIVATE "LINKER:--wrap=sys_malloc" "LINKER:--wrap=sys_free")
add_test(NAME NXFoundation_26 COMMAND NXFoundation_26)
