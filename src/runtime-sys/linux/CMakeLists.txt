# SPDX-License-Identifier: Apache-2.0
set(NAME "runtime-sys")

# Find OpenSSL
find_package(OpenSSL REQUIRED)

add_library(${NAME} STATIC
    abort.c
    env.c
    sys.c
    timer.c
    ../openssl/hash.c
    ../posix/date.c
    ../posix/memory.c
    ../posix/puts.c
    ../posix/random.c
    ../posix/signal.c
    ../posix/sleep.c
    ../posix/timestamp.c
    ../pthreads/mutex.c
    ../pthreads/cond.c
    ../pthreads/thread.c
    ../pthreads/waitgroup.c
    ../all/date.c
    ../all/event.c
    ../all/hash.c
    ../all/hashtable.c
    ../all/mutex.c
    ../all/panicf.c
    ../all/printf.c
    ../all/strcmp.c
)
if(NOT (CMAKE_OBJC_COMPILER_ID STREQUAL "Clang" AND PROCESSOR_NAME_LOWER MATCHES "^(x86_64|x86-64|amd64)$"))
    target_sources(${NAME} PRIVATE exception.c)
endif()
target_include_directories(${NAME} PRIVATE
    ${CMAKE_CURRENT_LIST_DIR}/../../../include
    ${TOOLCHAIN_PATH}/include
)
target_link_libraries(${NAME} PRIVATE
    OpenSSL::SSL
    OpenSSL::Crypto
    pthread
)
