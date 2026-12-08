// SPDX-License-Identifier: MIT-0
#include <runtime-sys/sys.h>
#include <stdio.h>
#include <limits.h>
#define STB_SPRINTF_IMPLEMENTATION
#include <stb_sprintf.h>

sys_mutex_t sys_mutex_init(void) { return (sys_mutex_t){.init = true}; }
bool sys_mutex_lock(sys_mutex_t *m) {
    uintptr_t self = (uintptr_t)sys_thread_current();
    if (!m->init || m->align == self) return false;
    while (m->align) sys_thread_yield();
    m->align = self;
    return true;
}
bool sys_mutex_unlock(sys_mutex_t *m) {
    if (!m->init || m->align != (uintptr_t)sys_thread_current()) return false;
    m->align = 0;
    return true;
}
void sys_mutex_finalize(sys_mutex_t *m) { m->init = false; }
sys_cond_t sys_cond_init(void) { return (sys_cond_t){.init = true}; }
void sys_cond_finalize(sys_cond_t *c) { c->init = false; }
bool sys_cond_broadcast(sys_cond_t *c) { ++c->align; return c->init; }

extern void amd64_wait_for_event(void);
bool sys_cond_wait(sys_cond_t *c, sys_mutex_t *m) {
    if (!c->init || !sys_mutex_unlock(m)) return false;
    uint64_t generation = c->align;
    while (generation == c->align) {
        sys_thread_yield();
        if (generation == c->align) amd64_wait_for_event();
    }
    return sys_mutex_lock(m);
}

uint8_t sys_thread_numcores(void) { return 1; }
uint8_t sys_thread_core(void) { return 0; }
uint32_t sys_random_uint32(void) {
    uint32_t value;
    unsigned char ok;
    do { __asm__ volatile("rdrand %0; setc %1" : "=r"(value), "=qm"(ok)); } while (!ok);
    return value;
}
uint64_t sys_random_uint64(void) {
    uint64_t high = sys_random_uint32();
    return (high << 32) | sys_random_uint32();
}
bool sys_env_signalhandler(sys_env_signal_t mask, sys_env_signal_callback_t cb) {
    (void)mask; (void)cb;
    return false;
}
extern void _sys_printf_init(void);
void sys_init(void) { _sys_printf_init(); }
void sys_exit(void) {}
int printf(const char *format, ...) {
    va_list args;
    va_start(args, format);
    int n = (int)sys_vprintf(format, args);
    va_end(args);
    return n;
}
int snprintf(char *s, size_t size, const char *format, ...) {
    va_list args;
    va_start(args, format);
    int n = stbsp_vsnprintf(s, size > INT_MAX ? INT_MAX : (int)size, format, args);
    va_end(args);
    return n;
}
extern int *__errno_location(void);
int *___errno_location(void) { return __errno_location(); }
const char __utc[] = "UTC";
