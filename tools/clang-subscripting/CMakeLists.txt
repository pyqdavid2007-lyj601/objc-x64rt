# SPDX-License-Identifier: MIT-0
cmake_minimum_required(VERSION 3.25)
project(objc-subscripting LANGUAGES CXX)
find_package(Clang CONFIG REQUIRED)

add_library(objc-subscripting MODULE subscripting.cpp)
target_compile_features(objc-subscripting PRIVATE cxx_std_17)
target_include_directories(objc-subscripting SYSTEM PRIVATE ${CLANG_INCLUDE_DIRS} ${LLVM_INCLUDE_DIRS})
target_link_libraries(objc-subscripting PRIVATE clang-cpp LLVM)
