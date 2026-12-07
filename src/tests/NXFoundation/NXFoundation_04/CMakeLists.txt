set(NAME "NXFoundation_04")
add_executable(${NAME}
    main.m
)
target_link_libraries(${NAME} PRIVATE
    Foundation
)
add_test(NAME ${NAME} COMMAND ${NAME})
