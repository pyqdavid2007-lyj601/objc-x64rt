# SPDX-License-Identifier: Apache-2.0 AND MIT-0
# Modified by objc-x64rt.
set(NAME "objc-gcc")

add_library(${NAME} STATIC
    arc.m
    blocks.c
    block-copy.m
    weak.c
    property.m
    category.c
    class.c
    dtable.c
    hash.c
    method.c
    selector.c
    init.m
    message.c
    module.c
    NXConstantString.m
    Object.m
    Protocol.m
    protocol.c
    statics.c
)
if(CMAKE_EXECUTABLE_FORMAT STREQUAL "ELF" AND CMAKE_OBJC_COMPILER_ID STREQUAL "Clang"
   AND PROCESSOR_NAME_LOWER MATCHES "^(x86_64|x86-64|amd64)$")
    target_sources(${NAME} PRIVATE exception.c)
endif()
target_include_directories(${NAME} PRIVATE
    ${CMAKE_CURRENT_LIST_DIR}/../../include/runtime-gcc
    ${CMAKE_CURRENT_LIST_DIR}/../../include
)
target_link_libraries(${NAME} PUBLIC
    runtime-sys
)
target_compile_options(${NAME} INTERFACE
    "$<$<COMPILE_LANG_AND_ID:OBJC,Clang,AppleClang>:-fblocks>"
)
