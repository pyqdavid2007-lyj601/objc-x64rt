# SPDX-License-Identifier: MIT-0
cmake_minimum_required(VERSION 3.25)
if(CMAKE_SOURCE_DIR STREQUAL CMAKE_CURRENT_SOURCE_DIR)
    project(CoreFoundation LANGUAGES C)
endif()
add_library(CoreFoundation STATIC CFData.c CFValue.c CFCollection.c)
target_include_directories(CoreFoundation PUBLIC ${CMAKE_CURRENT_SOURCE_DIR}/../../include)
