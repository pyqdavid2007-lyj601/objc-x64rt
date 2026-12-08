# SPDX-License-Identifier: Apache-2.0 AND MIT-0
# Modified by objc-x64rt.
set(NAME "Foundation")

add_library(${NAME} STATIC
    NXArch.m
    NXArray.m
    NXAutoreleasePool.m
    NXData.m
    NXDate.m
    NXLog.m
    NXNotFound.m
    NXNull.m
    NXNumber.m
    NXNumberBool.m
    NXNumberInt16.m
    NXNumberInt32.m
    NXNumberInt64.m
    NXNumberUnsignedInt16.m
    NXNumberUnsignedInt32.m
    NXNumberUnsignedInt64.m
    NXNumberZero.m
    NXMap.m
    NXMap+hash.c
    NXObject.m
    NXString.m
    NXString+format.m
    NXTimeInterval.m
    NXThread.m
    NXZone.m
    NXZone+arena.c
    NXZone+malloc.m
)
target_include_directories(${NAME} PRIVATE
    ${CMAKE_CURRENT_LIST_DIR}/../../include/runtime-${RUNTIME}
    ${CMAKE_CURRENT_LIST_DIR}/../../include
)
target_link_libraries(${NAME} PUBLIC
    objc-gcc
    CoreFoundation
)

set(OBJC_SUBSCRIPT_PLUGIN "" CACHE FILEPATH "Host Clang plugin for GCC-runtime object subscripting")
if(OBJC_SUBSCRIPT_PLUGIN AND RUNTIME STREQUAL "gcc" AND CMAKE_OBJC_COMPILER_ID MATCHES "Clang")
    add_library(FoundationSubscripts INTERFACE)
    target_link_libraries(FoundationSubscripts INTERFACE Foundation)
    target_compile_options(FoundationSubscripts INTERFACE
        "$<$<COMPILE_LANGUAGE:OBJC,OBJCXX>:-fplugin=${OBJC_SUBSCRIPT_PLUGIN}>")
endif()

if(RUNTIME STREQUAL "gcc" AND CMAKE_OBJC_COMPILER_ID STREQUAL "Clang"
   AND CMAKE_EXECUTABLE_FORMAT STREQUAL "ELF"
    AND PROCESSOR_NAME_LOWER MATCHES "^(x86_64|x86-64|amd64)$")
    set_source_files_properties(NXArray.m NXMap.m PROPERTIES COMPILE_OPTIONS "-fexceptions")
    add_library(FoundationWeakLocals INTERFACE)
    target_link_libraries(FoundationWeakLocals INTERFACE Foundation)
    target_compile_options(FoundationWeakLocals INTERFACE
        "$<$<COMPILE_LANGUAGE:OBJC,OBJCXX>:-Xclang=-fobjc-runtime-has-weak;-Xclang=-fobjc-weak>")
    # Clang emits weak imports, which alone do not extract a static archive member.
    target_link_options(FoundationWeakLocals INTERFACE "LINKER:-u,objc_initWeak")

    add_library(FoundationARC INTERFACE)
    add_library(FoundationExceptions INTERFACE)
    foreach(target FoundationARC FoundationExceptions)
        target_link_libraries(${target} INTERFACE Foundation)
        target_include_directories(${target} INTERFACE
            ${CMAKE_CURRENT_LIST_DIR}/../../include/runtime-gcc
            ${CMAKE_CURRENT_LIST_DIR}/../../include)
    endforeach()
    target_compile_options(FoundationARC INTERFACE
        "$<$<COMPILE_LANGUAGE:OBJC,OBJCXX>:-fobjc-runtime=objfw;-fobjc-arc;-fconstant-string-class=NXConstantString>")
    target_link_options(FoundationARC INTERFACE "LINKER:-u,__objc_class_name_NXConstantString")

    target_compile_options(FoundationExceptions INTERFACE
        "$<$<COMPILE_LANGUAGE:OBJC,OBJCXX>:-fexceptions;-fobjc-exceptions;-fobjc-arc-exceptions>")
endif()

