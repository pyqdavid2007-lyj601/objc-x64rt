# SPDX-License-Identifier: Apache-2.0 AND MIT-0
# Modified by objc-x64rt.
set(NAME "objc-gcc")

add_library(${NAME} STATIC
    blocks.c
    category.c
    class.c
    dtable.c
    hash.c
    init.m
    message.c
    module.c
    NXConstantString.m
    Object.m
    Protocol.m
    protocol.c
    statics.c
)
target_include_directories(${NAME} PRIVATE
    ${CMAKE_CURRENT_LIST_DIR}/../../include/runtime-gcc
    ${CMAKE_CURRENT_LIST_DIR}/../../include
)
target_link_libraries(${NAME} PUBLIC
    runtime-sys
)
