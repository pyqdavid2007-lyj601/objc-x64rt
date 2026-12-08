# SPDX-License-Identifier: MIT-0
function(amd64_sources target directory)
    list(TRANSFORM ARGN PREPEND "${directory}/")
    target_sources(${target} PRIVATE ${ARGN})
endfunction()

add_library(amd64-cxxabi STATIC)
amd64_sources(amd64-cxxabi "${cxxabi}/src" cxa_aux_runtime.cpp cxa_default_handlers.cpp cxa_handlers.cpp
    cxa_virtual.cpp stdlib_exception.cpp stdlib_typeinfo.cpp stdlib_new_delete.cpp abort_message.cpp
    fallback_malloc.cpp private_typeinfo.cpp stdlib_stdexcept.cpp cxa_exception.cpp cxa_personality.cpp)
add_library(amd64-cxx STATIC "${sys}/amd64/cxx-platform.cpp")
amd64_sources(amd64-cxx "${LIBCXX}/src" algorithm.cpp atomic.cpp barrier.cpp call_once.cpp
    condition_variable.cpp condition_variable_destructor.cpp error_category.cpp expected.cpp functional.cpp
    future.cpp memory.cpp mutex.cpp mutex_destructor.cpp optional.cpp shared_mutex.cpp stdexcept.cpp
    string.cpp system_error.cpp thread.cpp variant.cpp vector.cpp)
target_compile_definitions(amd64-cxx PRIVATE LIBCXX_BUILDING_LIBCXXABI)
target_sources(objc-gcc PRIVATE "${CMAKE_SOURCE_DIR}/src/runtime-gcc/objcxx.cpp"
    "${CMAKE_SOURCE_DIR}/src/runtime-gcc/objcxx-dispatch.c")
target_compile_definitions(objc-gcc PRIVATE OBJCXX_NATIVE_EXCEPTIONS)
foreach(target amd64-cxxabi amd64-cxx objc-gcc)
    target_include_directories(${target} PRIVATE "${unwind}/include" "${cxxabi}/include"
        "${cxxabi}/src" "${LIBCXX}/src")
    target_compile_definitions(${target} PRIVATE
        "$<$<COMPILE_LANGUAGE:CXX>:_LIBCXXABI_HAS_NO_THREADS;LIBCXXABI_BAREMETAL;LIBCXXABI_SILENT_TERMINATE;_LIBCPP_BUILDING_LIBRARY;NDEBUG>")
endforeach()

add_library(amd64-unwind STATIC)
amd64_sources(amd64-unwind "${unwind}/src" UnwindLevel1.c UnwindLevel1-gcc-ext.c
    libunwind.cpp UnwindRegistersSave.S UnwindRegistersRestore.S)
target_include_directories(amd64-unwind PRIVATE "${unwind}/include")
target_compile_definitions(amd64-unwind PRIVATE _LIBUNWIND_IS_BAREMETAL _LIBUNWIND_IS_NATIVE_ONLY
    _LIBUNWIND_HAS_NO_THREADS NDEBUG)
target_compile_options(amd64-unwind PRIVATE -fno-exceptions -fno-rtti)

add_library(amd64-libc STATIC "${sys}/amd64/errno.c")
if(USE_MUSL)
    target_include_directories(amd64-libc PRIVATE "${musl}/src/include" "${musl}/src/internal" "${musl}/src/errno")
    amd64_sources(amd64-libc "${musl}/src/string" memcpy.c memmove.c memset.c memcmp.c memchr.c strlen.c
        strnlen.c strcmp.c strncmp.c strstr.c strchr.c strchrnul.c strerror_r.c)
    amd64_sources(amd64-libc "${musl}/src/time" __secs_to_tm.c __tm_to_secs.c __month_to_secs.c
        __year_to_secs.c timegm.c gmtime_r.c)
    target_sources(amd64-libc PRIVATE "${musl}/src/stdlib/abs.c")
else()
    target_sources(amd64-libc PRIVATE "${CMAKE_BINARY_DIR}/mlibc/mlibc-guest.o")
    target_compile_definitions(amd64-libc PRIVATE GUEST_MLIBC)
endif()

add_library(runtime-sys STATIC "${sys}/posix/memory.c")
amd64_sources(runtime-sys "${sys}/amd64" thread.c task-switch.S heap.c system.c)
amd64_sources(runtime-sys "${sys}/all" date.c event.c hash.c hashtable.c mutex.c panicf.c printf.c strcmp.c)
set(mbed "${deps}/mbedtls-mbedtls-3.6.4")
target_sources(runtime-sys PRIVATE "${sys}/pico/hash.c")
amd64_sources(runtime-sys "${mbed}/library" md5.c sha256.c platform_util.c)
target_include_directories(runtime-sys PRIVATE "${sys}" "${mbed}/include"
    "${deps}/stb_sprintf-d9d1bb37d2ea313eb8a734452b178b2c27bbb951")
target_compile_definitions(runtime-sys PRIVATE MBEDTLS_CONFIG_FILE="pico/mbedtls_config.h")
add_library(runtime-hw STATIC "${platform}/pc/pc.c" "${platform}/pc/platform.c" "${platform}/pc/entry.S")
amd64_sources(runtime-hw "${CMAKE_SOURCE_DIR}/src/runtime-hw/stub" power.c watchdog.c led.c pwm.c)
set_source_files_properties("${platform}/pc/pc.c" PROPERTIES COMPILE_OPTIONS "-mgeneral-regs-only")
