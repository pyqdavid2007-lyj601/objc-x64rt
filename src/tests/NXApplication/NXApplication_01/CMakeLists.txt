# SPDX-License-Identifier: Apache-2.0 AND MIT-0
# Modified by objc-x64rt.
set(NAME "NXApplication_01")
add_executable(${NAME}
    main.m
)
target_link_libraries(${NAME} PRIVATE
    Application
)
target_compile_definitions(${NAME} PRIVATE
    NXApplicationTest
)

# Add test
add_test(NAME ${NAME} COMMAND ${NAME})

if(CMAKE_SYSTEM_NAME STREQUAL "Pico")
pico_add_extra_outputs(${NAME})
pico_enable_stdio_usb(${NAME} 1)
pico_enable_stdio_uart(${NAME} 0)
endif()
