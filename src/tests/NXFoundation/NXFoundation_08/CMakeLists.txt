set(NAME "NXFoundation_08")
add_executable(${NAME}
    main.m
)
target_link_libraries(${NAME} PRIVATE
    Application
)
add_test(NAME ${NAME} COMMAND ${NAME})
set_tests_properties(${NAME} PROPERTIES TIMEOUT 10)
