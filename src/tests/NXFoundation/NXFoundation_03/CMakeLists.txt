set(NAME "NXFoundation_03")
add_executable(${NAME}
    main.m
)
target_link_libraries(${NAME} PRIVATE
    Foundation
)
add_test(NAME ${NAME} COMMAND ${NAME})
