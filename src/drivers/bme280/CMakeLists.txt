# SPDX-License-Identifier: Apache-2.0

# BME280 Temperature, Pressure, and Humidity Sensor Driver
# Append source files to the parent DRIVER_SOURCES list
list(APPEND DRIVER_SOURCES
    ${CMAKE_CURRENT_LIST_DIR}/bme280.c
)

# Propagate the updated list to parent scope
set(DRIVER_SOURCES ${DRIVER_SOURCES} PARENT_SCOPE)
