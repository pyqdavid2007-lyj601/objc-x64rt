# SPDX-License-Identifier: MIT-0
add_library(OCFoundation STATIC OCFoundation.m)
target_link_libraries(OCFoundation PUBLIC Foundation)
target_include_directories(OCFoundation PUBLIC
    ${CMAKE_CURRENT_LIST_DIR}/../../include
    ${CMAKE_CURRENT_LIST_DIR}/../../include/runtime-${RUNTIME})
if(CMAKE_EXECUTABLE_FORMAT STREQUAL "ELF")
    target_link_options(OCFoundation INTERFACE "LINKER:-u,__objc_class_name_OCError")
    if(CMAKE_OBJC_COMPILER_ID STREQUAL "Clang" AND PROCESSOR_NAME_LOWER MATCHES "^(x86_64|x86-64|amd64)$")
        target_compile_options(OCFoundation PRIVATE -fexceptions)
    endif()
endif()
