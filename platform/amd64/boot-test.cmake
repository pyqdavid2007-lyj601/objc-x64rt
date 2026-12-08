# SPDX-License-Identifier: MIT-0
execute_process(COMMAND "${QEMU}" -machine pc -accel tcg -cpu max -m 32M -smp 1
    -kernel "${IMAGE}" -display none -monitor none -serial stdio -no-reboot
    -device isa-debug-exit,iobase=0xf4,iosize=4
    RESULT_VARIABLE status OUTPUT_VARIABLE serial ERROR_VARIABLE errors TIMEOUT 30)
if(NOT "${status}" STREQUAL "1" OR NOT serial MATCHES "GUEST RESULT 0[\r\n]")
    message(FATAL_ERROR "QEMU: ${status}\n${serial}\n${errors}")
endif()
message("${serial}")
