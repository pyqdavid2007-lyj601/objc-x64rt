# SPDX-License-Identifier: MIT-0
enable_language(OBJCXX)
if(NOT CMAKE_EXECUTABLE_FORMAT STREQUAL "ELF" OR NOT CMAKE_OBJCXX_COMPILER_ID STREQUAL "Clang")
    message(FATAL_ERROR "Use cmake/toolchains/amd64-baremetal.cmake with an ELF-targeting Clang")
endif()
set(RUNTIME gcc)
set(CMAKE_CXX_STANDARD 26)
set(CMAKE_OBJCXX_STANDARD 26)
foreach(lang CXX OBJCXX)
    set(CMAKE_${lang}_STANDARD_REQUIRED ON)
    if(NOT DEFINED CMAKE_${lang}26_STANDARD_COMPILE_OPTION)
        set(CMAKE_${lang}26_STANDARD_COMPILE_OPTION "-std=c++2c")
        set(CMAKE_${lang}26_EXTENSION_COMPILE_OPTION "-std=gnu++2c")
    endif()
endforeach()
set(default_libc musl)
if(NOT "$ENV{LIBC}" STREQUAL "")
    set(default_libc "$ENV{LIBC}")
endif()
set(OBJC_LIBC "${default_libc}" CACHE STRING "AMD64 bare-metal libc (musl or mlibc)")
set_property(CACHE OBJC_LIBC PROPERTY STRINGS musl mlibc)
set(OBJC_BAREMETAL_APP "" CACHE PATH "Application source directory for the bootable image")
set(OBJC_BAREMETAL_ARC "" CACHE STRING "Semicolon-separated .m filenames compiled with ARC")
set(OBJC_BAREMETAL_MRC "" CACHE STRING "Semicolon-separated .mm filenames compiled without ARC")
set(platform "${CMAKE_CURRENT_SOURCE_DIR}/platform/amd64")
set(sys "${CMAKE_CURRENT_SOURCE_DIR}/src/runtime-sys")
set(deps "${CMAKE_CURRENT_BINARY_DIR}/deps")
set(CMAKE_ARCHIVE_OUTPUT_DIRECTORY "${CMAKE_CURRENT_BINARY_DIR}/lib")
find_program(BASH_EXECUTABLE bash REQUIRED)
find_program(LLVM_OBJCOPY llvm-objcopy REQUIRED)
find_package(Python3 REQUIRED COMPONENTS Interpreter)
execute_process(COMMAND "${CMAKE_COMMAND}" -E env "LIBC=${OBJC_LIBC}"
    "${BASH_EXECUTABLE}" "${platform}/dependencies.sh"
    WORKING_DIRECTORY "${CMAKE_CURRENT_BINARY_DIR}" COMMAND_ERROR_IS_FATAL ANY)
execute_process(COMMAND "${CMAKE_C_COMPILER}" -print-resource-dir
    OUTPUT_VARIABLE resource OUTPUT_STRIP_TRAILING_WHITESPACE COMMAND_ERROR_IS_FATAL ANY)

set(musl "${deps}/musl-1.2.5")
set(LIBCXX "${deps}/libcxx-21.1.8.src")
set(cxxabi "${deps}/libcxxabi-21.1.8.src")
set(unwind "${deps}/libunwind-21.1.8.src")
set(OUTPUT "${CMAKE_CURRENT_BINARY_DIR}/cxx-include")
if(OBJC_LIBC STREQUAL "musl")
    set(USE_MUSL ON)
    set(c_headers "${CMAKE_CURRENT_BINARY_DIR}/headers" "${musl}/arch/x86_64"
        "${musl}/arch/generic" "${musl}/include")
else()
    set(USE_MUSL OFF)
    set(c_headers "${CMAKE_CURRENT_BINARY_DIR}/mlibc/sysroot/usr/include")
endif()
include("${platform}/cxxabi-headers.cmake")
add_compile_options(-ffreestanding -nostdinc -mno-red-zone -fno-stack-protector -fno-pic
    -femulated-tls -ffunction-sections -fdata-sections -funwind-tables)
if(NOT CMAKE_BUILD_TYPE)
    add_compile_options(-O1)
endif()
add_compile_definitions(_GNU_SOURCE SYSTEM_NAME="baremetal" SYSTEM_PROCESSOR="x86-64")
include_directories("${CMAKE_CURRENT_SOURCE_DIR}/include" "${CMAKE_CURRENT_SOURCE_DIR}/include/runtime-gcc"
    "${sys}/amd64" "$<$<COMPILE_LANGUAGE:CXX,OBJCXX>:${OUTPUT}>"
    "$<$<COMPILE_LANGUAGE:CXX,OBJCXX>:${LIBCXX}/include>")
include_directories(SYSTEM ${c_headers})
# CMake omits implicit include directories, but -nostdinc disables Clang's defaults.
add_compile_options("-isystem${resource}/include")
add_compile_options("$<$<COMPILE_LANGUAGE:OBJC,OBJCXX>:-fblocks;-fconstant-string-class=NXConstantString;-fexceptions;-fobjc-exceptions>"
    "$<$<COMPILE_LANGUAGE:OBJC>:-fobjc-runtime=gcc>"
    "$<$<COMPILE_LANGUAGE:OBJCXX>:-fobjc-runtime=gnustep-1.8;-Xclang=-fobjc-dispatch-method=legacy;-fobjc-arc;-fobjc-arc-exceptions>")

# These plugins run in the build machine's Clang, not in the target image.
function(amd64_host_plugin name module output)
    set(dir "${CMAKE_BINARY_DIR}/host-tools/${name}")
    if(CMAKE_HOST_WIN32)
        set(suffix ".dll")
    else()
        set(suffix ".so")
    endif()
    set(plugin "${dir}/lib${module}${suffix}")
    file(GLOB inputs CONFIGURE_DEPENDS "${CMAKE_SOURCE_DIR}/tools/${name}/*.cpp")
    add_custom_command(OUTPUT "${plugin}"
        COMMAND "${CMAKE_COMMAND}" -G Ninja -S "${CMAKE_SOURCE_DIR}/tools/${name}" -B "${dir}"
            "-DCMAKE_CXX_COMPILER=${CMAKE_CXX_COMPILER}" -DCMAKE_BUILD_TYPE=Release
        COMMAND "${CMAKE_COMMAND}" --build "${dir}"
        DEPENDS ${inputs} "${CMAKE_SOURCE_DIR}/tools/${name}/CMakeLists.txt" VERBATIM)
    set(${output} "${plugin}" PARENT_SCOPE)
endfunction()
amd64_host_plugin(clang-objcxx objcxx-ivars ivar_plugin)
amd64_host_plugin(clang-subscripting objc-subscripting subscript_plugin)
add_custom_target(amd64-host-tools DEPENDS "${ivar_plugin}" "${subscript_plugin}")

add_subdirectory(src/CoreFoundation)
add_subdirectory(src/runtime-gcc)
add_subdirectory(src/Foundation)
add_subdirectory(src/OCFoundation)
include("${platform}/libraries.cmake")
add_subdirectory(src/Application)

set(image_libraries Application OCFoundation Foundation objc-gcc CoreFoundation
    runtime-hw runtime-sys amd64-cxx amd64-cxxabi amd64-unwind amd64-libc)
add_custom_target(amd64-sdk DEPENDS ${image_libraries} amd64-host-tools)
# External image builders link the same archives, including the board startup.
set(link_files "")
foreach(lib IN LISTS image_libraries)
    string(APPEND link_files "\"$<TARGET_FILE:${lib}>\"\n")
endforeach()
file(GENERATE OUTPUT "${CMAKE_BINARY_DIR}/amd64-libraries.rsp" CONTENT "${link_files}")
set(launcher "${Python3_EXECUTABLE};${platform}/compile-objcxx.py;${ivar_plugin};${LLVM_OBJCOPY}")

if(OBJC_BAREMETAL_APP)
    file(GLOB app_sources CONFIGURE_DEPENDS "${OBJC_BAREMETAL_APP}/*.c" "${OBJC_BAREMETAL_APP}/*.m"
        "${OBJC_BAREMETAL_APP}/*.mm" "${OBJC_BAREMETAL_APP}/*.cpp")
else()
    set(app_sources "${platform}/pc/main.m")
endif()
add_executable(amd64-baremetal ${app_sources})
set_target_properties(amd64-baremetal PROPERTIES SUFFIX ".elf" LINKER_LANGUAGE C
    OBJCXX_COMPILER_LAUNCHER "${launcher}" LINK_DEPENDS "${platform}/pc/layout.ld")
set(objc_app OFF)
foreach(source IN LISTS app_sources)
    get_filename_component(name "${source}" NAME)
    if(name MATCHES "\\.mm$")
        set_property(SOURCE "${source}" APPEND PROPERTY OBJECT_DEPENDS
            "${ivar_plugin}" "${platform}/compile-objcxx.py")
    endif()
    if(name MATCHES "\\.mm?$")
        set(objc_app ON)
    endif()
    if(name IN_LIST OBJC_BAREMETAL_ARC)
        set_property(SOURCE "${source}" APPEND PROPERTY COMPILE_OPTIONS
            -fobjc-runtime=objfw -fobjc-arc -fobjc-arc-exceptions)
    elseif(name IN_LIST OBJC_BAREMETAL_MRC)
        set_property(SOURCE "${source}" APPEND PROPERTY COMPILE_OPTIONS -fno-objc-arc)
    elseif(name MATCHES "\\.m$")
        set_property(SOURCE "${source}" APPEND PROPERTY OBJECT_DEPENDS "${subscript_plugin}")
        set_property(SOURCE "${source}" APPEND PROPERTY COMPILE_OPTIONS
            "-fplugin=${subscript_plugin}" -Xclang=-fobjc-runtime-has-weak -Xclang=-fobjc-weak)
    endif()
endforeach()
if(objc_app)
    target_link_libraries(amd64-baremetal PRIVATE ${image_libraries})
    target_link_options(amd64-baremetal PRIVATE "LINKER:-u,__objc_class_name_NXConstantString" "LINKER:-u,objc_initWeak")
else()
    target_link_libraries(amd64-baremetal PRIVATE CoreFoundation runtime-hw runtime-sys
        amd64-cxx amd64-cxxabi amd64-unwind amd64-libc)
endif()
target_link_options(amd64-baremetal PRIVATE -nostdlib -static -fuse-ld=lld
    "LINKER:-m,elf_x86_64,--gc-sections,--eh-frame-hdr,-u,start32" "LINKER:-T,${platform}/pc/layout.ld")
add_custom_command(TARGET amd64-baremetal POST_BUILD
    COMMAND "${LLVM_OBJCOPY}" -O binary "$<TARGET_FILE:amd64-baremetal>" "${CMAKE_BINARY_DIR}/amd64-baremetal.bin"
    BYPRODUCTS "${CMAKE_BINARY_DIR}/amd64-baremetal.bin" VERBATIM)

include(CTest)
if(BUILD_TESTING)
    find_program(QEMU_SYSTEM_X86_64 qemu-system-x86_64 HINTS "$ENV{ProgramFiles}/qemu")
    if(QEMU_SYSTEM_X86_64)
        add_test(NAME amd64-boot COMMAND "${CMAKE_COMMAND}" "-DQEMU=${QEMU_SYSTEM_X86_64}"
            "-DIMAGE=${CMAKE_BINARY_DIR}/amd64-baremetal.bin" -P "${platform}/boot-test.cmake")
    endif()
endif()
