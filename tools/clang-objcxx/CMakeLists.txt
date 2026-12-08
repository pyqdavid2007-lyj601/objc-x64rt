# SPDX-License-Identifier: MIT-0
cmake_minimum_required(VERSION 3.25)
project(objcxx-ivars LANGUAGES CXX)
find_package(Clang CONFIG REQUIRED)
add_library(objcxx-ivars MODULE ivars.cpp)
target_compile_features(objcxx-ivars PRIVATE cxx_std_17)
target_include_directories(objcxx-ivars SYSTEM PRIVATE ${CLANG_INCLUDE_DIRS} ${LLVM_INCLUDE_DIRS})
target_link_libraries(objcxx-ivars PRIVATE clang-cpp LLVM)
