// SPDX-License-Identifier: MIT-0
#include "pc.h"
#include <runtime-hw/hw.h>
#include <time.h>

volatile uint64_t clock_ticks;
volatile unsigned keyboard_irqs;
unsigned hardware_polls, network_polls;
static volatile uint8_t codes[64], head, tail;
static volatile bool overflow;
static bool key_down;
static hw_gpio_callback_t gpio_callback;
static void *gpio_context;
static hw_gpio_mode_t pin_mode;
static int64_t rtc_epoch;

struct gate {
    uint16_t low, selector;
    uint8_t ist, flags;
    uint16_t mid;
    uint32_t high, reserved;
} __attribute__((packed));
static struct gate idt[256];

__attribute__((interrupt)) static void pit_interrupt(void *frame) {
    (void)frame;
    ++clock_ticks;
    out8(0x20, 0x20);
}
__attribute__((interrupt)) static void keyboard_interrupt(void *frame) {
    (void)frame;
    uint8_t code = in8(0x60);
    uint8_t next = (head + 1) % sizeof(codes);
    if (next == tail) overflow = true;
    else {
        codes[head] = code;
        head = next;
    }
    ++keyboard_irqs;
    out8(0x20, 0x20);
}
static void gate(unsigned vector, void (*handler)(void *)) {
    uintptr_t addr = (uintptr_t)handler;
    idt[vector] = (struct gate){addr, 8, 0, 0x8e, addr >> 16, addr >> 32, 0};
}

static uint8_t cmos(uint8_t reg) {
    out8(0x70, reg);
    return in8(0x71);
}
static unsigned rtc_field(uint8_t value, bool binary) {
    return binary ? value : (value >> 4) * 10 + (value & 15);
}
static int64_t read_rtc(void) {
    uint8_t sec, min, hour, day, month, year, status;
    do {
        while (cmos(0x0a) & 0x80) {}
        sec = cmos(0); min = cmos(2); hour = cmos(4);
        day = cmos(7); month = cmos(8); year = cmos(9); status = cmos(0x0b);
    } while ((cmos(0x0a) & 0x80) || sec != cmos(0));
    bool binary = status & 4;
    int h = rtc_field(hour & 127, binary);
    if (!(status & 2)) h = h % 12 + ((hour & 128) ? 12 : 0);
    struct tm tm = {.tm_year = 100 + rtc_field(year, binary),
                    .tm_mon = rtc_field(month, binary) - 1,
                    .tm_mday = rtc_field(day, binary), .tm_hour = h,
                    .tm_min = rtc_field(min, binary), .tm_sec = rtc_field(sec, binary)};
    return timegm(&tm);
}
void pc_start(void) {
    out8(0x3fb, 0x80); out8(0x3f8, 1); out8(0x3f9, 0);
    out8(0x3fb, 3); out8(0x3fa, 7); out8(0x3fc, 3);
    rtc_epoch = read_rtc();
    gate(32, pit_interrupt);
    gate(33, keyboard_interrupt);
    struct { uint16_t limit; uintptr_t base; } __attribute__((packed))
        descriptor = {sizeof(idt) - 1, (uintptr_t)idt};
    __asm__ volatile("lidt %0" :: "m"(descriptor));
    out8(0x20, 0x11); out8(0xa0, 0x11);
    out8(0x21, 32); out8(0xa1, 40);
    out8(0x21, 4); out8(0xa1, 2);
    out8(0x21, 1); out8(0xa1, 1);
    out8(0xa1, 0xff); out8(0x21, 0xfc);
    out8(0x43, 0x36);
    out8(0x40, 1193 & 255); out8(0x40, 1193 >> 8);
    __asm__ volatile("sti");
}
void sys_putch(char c) {
    while (!(in8(0x3fd) & 0x20)) {}
    out8(0x3f8, c);
}
uint8_t pc_serial_getch(void) {
    while (!(in8(0x3fd) & 0x01)) wait_for_tick();
    return in8(0x3f8);
}
void sys_puts(const char *s) {
    if (s) while (*s) sys_putch(*s++);
}
void wait_for_tick(void) { __asm__ volatile("hlt" ::: "memory"); }
void sys_sleep(int32_t ms) {
    uint64_t start = clock_ticks;
    while (ms > 0 && clock_ticks - start < (uint32_t)ms) {
        sys_thread_yield();
        wait_for_tick();
    }
}
bool sys_date_get_now(sys_date_t *date) {
    if (!date) return false;
    uint64_t ticks = clock_ticks;
    *date = (sys_date_t){rtc_epoch + (int64_t)(ticks / 1000), (ticks % 1000) * 1000000, 0};
    return true;
}
uint64_t sys_date_get_timestamp(void) { return clock_ticks; }
void hw_init(void) {}
void hw_exit(void) {}
void net_poll(void) { ++network_polls; }
void hw_poll(void) {
    ++hardware_polls;
    if (overflow) sys_panicf("keyboard input overflow");
    while (tail != head) {
        uint8_t code = codes[tail];
        tail = (tail + 1) % sizeof(codes);
        if ((code & 0x7f) != 0x1e) continue; /* translated set-1 A */
        bool down = !(code & 0x80);
        if (down == key_down) continue;
        key_down = down;
        if (gpio_callback && pin_mode == HW_GPIO_INPUT)
            gpio_callback(0, 12, down ? HW_GPIO_RISING : HW_GPIO_FALLING, gpio_context);
    }
}
uint8_t hw_gpio_count(uint8_t bank) { return bank == 0 ? 13 : 0; }
hw_gpio_t hw_gpio_init(uint8_t bank, uint8_t pin, hw_gpio_mode_t mode) {
    if (bank || pin != 12 || mode != HW_GPIO_INPUT) return (hw_gpio_t){0};
    pin_mode = mode;
    return (hw_gpio_t){.pin = pin, .bank = bank, .mask = 1ULL << pin};
}
void hw_gpio_set_callback(hw_gpio_callback_t cb, void *ctx) { gpio_callback = cb; gpio_context = ctx; }
hw_gpio_mode_t hw_gpio_get_mode(hw_gpio_t *pin) { (void)pin; return pin_mode; }
void hw_gpio_set_mode(hw_gpio_t *pin, hw_gpio_mode_t mode) { (void)pin; pin_mode = mode; }
bool hw_gpio_get(hw_gpio_t *pin) { return pin->pin == 12 && key_down; }
void hw_gpio_set(hw_gpio_t *pin, bool value) { (void)pin; (void)value; sys_panicf("input only"); }
void hw_gpio_finalize(hw_gpio_t *pin) { pin->mask = 0; pin_mode = HW_GPIO_NONE; }
