// SPDX-License-Identifier: MIT-0
#include "pc.h"
#include <stdlib.h>

struct alarm { sys_timer_t *timer; uint64_t deadline; unsigned fires; };
static struct alarm alarms[16];
unsigned active_timers(void) {
    unsigned count = 0;
    for (unsigned i = 0; i < sizeof(alarms)/sizeof(*alarms); i++)
        if (alarms[i].timer) ++count;
    return count;
}
sys_timer_t sys_timer_init(uint32_t ms, void *data, void (*cb)(sys_timer_t *)) {
    return (sys_timer_t){.interval = ms, .callback = cb, .userdata = data};
}
bool sys_timer_valid(sys_timer_t *timer) { return timer && timer->ctx.ptr; }
bool sys_timer_start(sys_timer_t *timer) {
    if (!timer || !timer->callback || !timer->interval || sys_timer_valid(timer)) return false;
    for (unsigned i = 0; i < sizeof(alarms)/sizeof(*alarms); i++) {
        if (!alarms[i].timer) {
            alarms[i] = (struct alarm){timer, clock_ticks + timer->interval};
            timer->ctx.ptr = &alarms[i];
            return true;
        }
    }
    return false;
}
bool sys_timer_finalize(sys_timer_t *timer) {
    if (!sys_timer_valid(timer)) return false;
    struct alarm *alarm = timer->ctx.ptr;
    sys_printf("TIMER stop interval_ms=%u fires=%u\n", timer->interval, alarm->fires);
    alarm->timer = NULL;
    timer->ctx.ptr = NULL;
    return true;
}
void dispatch_timers(void) {
    for (unsigned i = 0; i < sizeof(alarms)/sizeof(*alarms); i++) {
        sys_timer_t *timer = alarms[i].timer;
        if (timer && clock_ticks >= alarms[i].deadline) {
            alarms[i].deadline = clock_ticks + timer->interval;
            alarms[i].fires++;
            timer->callback(timer);
        }
    }
}

void amd64_wait_for_event(void) {
    wait_for_tick();
    dispatch_timers();
}
void finish(unsigned code) {
    __asm__ volatile("outl %0, $0xf4" :: "a"(code));
    for (;;) __asm__ volatile("cli; hlt");
}
void sys_abort(void) { sys_puts("\nGUEST PANIC\n"); finish(1); }
void abort(void) { sys_abort(); __builtin_unreachable(); }
extern int amd64_application_main(int argc, char **argv);
extern void init_static_objects(void);
extern void finish_static_objects(void);
void amd64_start(void) {
    pc_start();
    sys_init();
    sys_puts("\nAMD64 bare metal\n");
    init_static_objects();
    char name[] = "application";
    char *argv[] = {name, NULL};
    int result = amd64_application_main(1, argv);
    finish_static_objects();
    sys_printf("\nGUEST RESULT %d\n", result);
    finish(result ? 1 : 0);
}
