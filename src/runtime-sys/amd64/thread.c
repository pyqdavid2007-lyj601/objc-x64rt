// SPDX-License-Identifier: MIT-0
#include <runtime-sys/sys.h>
#include <stdlib.h>
#include <string.h>

struct destructor {
    void (*call)(void *);
    void *value;
    struct destructor *next;
};

struct emutls_control {
    size_t size, alignment;
    uintptr_t index;
    const void *initial;
};

struct local_value {
    const void *key;
    void *value;
    struct local_value *next;
};

struct thread_handle {
    uintptr_t id;
    bool done, detached;
};

struct task {
    sys_thread_state_t local;
    /* Itanium ABI caught-exception stack and uncaught count, per AMD64 task. */
    struct eh_globals {
        void *caught;
        unsigned uncaught;
    } exceptions;
    void *sp;
    struct task *next;
    sys_thread_func_t function;
    void *argument;
    struct local_value *variables;
    struct destructor *destructors;
    struct thread_handle *handle;
    uintptr_t id;
};

static struct task boot = {.next = &boot, .id = 1};
static uintptr_t next_id = 2;
static struct task *current = &boot;
static struct task *retired;
extern void task_switch(void **old_sp, void *new_sp);

sys_thread_state_t *sys_thread_current(void) { return &current->local; }
struct eh_globals *__cxa_get_globals(void) { return &current->exceptions; }
struct eh_globals *__cxa_get_globals_fast(void) { return &current->exceptions; }

static struct destructor *program_destructors;
extern void guest_release_thread_keys(void) __attribute__((weak));
void *__dso_handle = &__dso_handle;

static int add_destructor(struct destructor **head, void (*call)(void *), void *value) {
    struct destructor *node = malloc(sizeof(*node));
    if (!node) return -1;
    *node = (struct destructor){call, value, *head};
    *head = node;
    return 0;
}

int __cxa_atexit(void (*call)(void *), void *value, void *dso) {
    (void)dso;
    return add_destructor(&program_destructors, call, value);
}

int __cxa_thread_atexit(void (*call)(void *), void *value, void *dso) {
    (void)dso;
    return add_destructor(&current->destructors, call, value);
}

static void run_destructors(struct destructor **head) {
    while (*head) {
        struct destructor *node = *head;
        *head = node->next;
        node->call(node->value);
        free(node);
    }
}

void *__emutls_get_address(struct emutls_control *control) {
    for (struct local_value *v = current->variables; v; v = v->next)
        if (v->key == control) return v->value;
    struct local_value *node = malloc(sizeof(*node));
    void *value = aligned_alloc(control->alignment, control->size);
    if (!node || !value) abort();
    if (control->initial) memcpy(value, control->initial, control->size);
    else memset(value, 0, control->size);
    *node = (struct local_value){control, value, current->variables};
    current->variables = node;
    return value;
}

static void release_locals(void) {
    while (current->variables) {
        struct local_value *node = current->variables;
        current->variables = node->next;
        free(node->value);
        free(node);
    }
}

void init_static_objects(void) {
    extern void (*ctors_start[])(void), (*ctors_end[])(void);
    for (void (**ctor)(void) = ctors_start; ctor != ctors_end; ++ctor) (*ctor)();
}

void finish_static_objects(void) {
    run_destructors(&current->destructors);
    if (guest_release_thread_keys) guest_release_thread_keys();
    run_destructors(&program_destructors);
    release_locals();
}

/* Byte zero is tested inline by Clang. Byte one denotes initialization
   in progress; waiters yield to the initializer on the cooperative CPU. */
int __cxa_guard_acquire(unsigned char *guard) {
    while (guard[1]) sys_thread_yield();
    if (guard[0]) return 0;
    guard[1] = 1;
    return 1;
}
void __cxa_guard_release(unsigned char *guard) { guard[0] = 1; guard[1] = 0; }
void __cxa_guard_abort(unsigned char *guard) { guard[1] = 0; }

static void reap(void) {
    free(retired);
    retired = NULL;
}

static void switch_to(struct task *next) {
    struct task *old = current;
    current = next;
    task_switch(&old->sp, next->sp);
    reap();
}

void sys_thread_yield(void) {
    if (current->next != current)
        switch_to(current->next);
}

static void task_main(void) {
    reap();
    current->function(current->argument);
    run_destructors(&current->destructors);
    if (guest_release_thread_keys) guest_release_thread_keys();
    release_locals();
    if (current->handle) {
        current->handle->done = true;
        if (current->handle->detached) free(current->handle);
    }
    struct task *prev = current->next;
    while (prev->next != current)
        prev = prev->next;
    prev->next = current->next;
    retired = current;
    switch_to(current->next);
    __builtin_unreachable();
}

static bool start_task(sys_thread_func_t function, void *argument, struct thread_handle *handle) {
    if (!function)
        return false;
    const size_t stack_size = 64 * 1024;
    struct task *task = malloc(sizeof(*task) + stack_size);
    if (!task)
        return false;
    uintptr_t top = (uintptr_t)((char *)(task + 1) + stack_size) & ~(uintptr_t)15;
    uintptr_t *frame = (uintptr_t *)(top - 9 * sizeof(uintptr_t));
    for (unsigned i = 0; i < 7; ++i)
        frame[i] = 0;
    __asm__ volatile("stmxcsr %0" : "=m"(*(uint32_t *)frame));
    __asm__ volatile("fnstcw %0" : "=m"(*((uint16_t *)frame + 2)));
    frame[7] = (uintptr_t)task_main;
    *task = (struct task){.sp = frame, .next = current->next,
                          .function = function, .argument = argument, .id = next_id++, .handle = handle};
    if (handle) handle->id = task->id;
    current->next = task;
    return true;
}

bool sys_thread_create(sys_thread_func_t function, void *argument) {
    return start_task(function, argument, NULL);
}

void *guest_thread_start(sys_thread_func_t function, void *argument) {
    struct thread_handle *handle = malloc(sizeof(*handle));
    if (handle) {
        *handle = (struct thread_handle){0};
        if (start_task(function, argument, handle)) return handle;
        free(handle);
    }
    return NULL;
}

uintptr_t guest_thread_id(struct thread_handle *handle) { return handle ? handle->id : 0; }
uintptr_t guest_current_id(void) { return current->id; }
void guest_thread_join(struct thread_handle *handle) {
    while (!handle->done) sys_thread_yield();
    free(handle);
}
void guest_thread_detach(struct thread_handle *handle) {
    if (handle->done) free(handle);
    else handle->detached = true;
}

bool sys_thread_create_on_core(sys_thread_func_t function, void *argument, uint8_t core) {
    return core == 0 && sys_thread_create(function, argument);
}
