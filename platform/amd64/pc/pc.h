// SPDX-License-Identifier: MIT-0
#pragma once
#include <runtime-sys/sys.h>

extern volatile uint64_t clock_ticks;
extern volatile unsigned keyboard_irqs;
extern unsigned hardware_polls, network_polls;
void pc_start(void);
uint8_t pc_serial_getch(void);
void wait_for_tick(void);
void dispatch_timers(void);
unsigned active_timers(void);
void finish(unsigned code) __attribute__((noreturn));

static inline void out8(uint16_t port, uint8_t value) {
    __asm__ volatile("outb %0, %1" :: "a"(value), "Nd"(port));
}
static inline uint8_t in8(uint16_t port) {
    uint8_t value;
    __asm__ volatile("inb %1, %0" : "=a"(value) : "Nd"(port));
    return value;
}
