// SPDX-License-Identifier: MIT-0
#include <__external_threading>
#include <chrono>
#include <cerrno>
#include <climits>
#include <cstdlib>
#include <runtime-sys/date.h>
#include <runtime-sys/thread.h>

extern "C" void *guest_thread_start(sys_thread_func_t, void *);
extern "C" uintptr_t guest_thread_id(void *);
extern "C" uintptr_t guest_current_id();
extern "C" void guest_thread_join(void *);
extern "C" void guest_thread_detach(void *);

_LIBCPP_BEGIN_NAMESPACE_STD
bool __libcpp_mutex_trylock(__libcpp_mutex_t *m) {
    if (m->depth) return false;
    m->owner = guest_current_id();
    m->depth = 1;
    return true;
}
int __libcpp_mutex_lock(__libcpp_mutex_t *m) {
    while (!__libcpp_mutex_trylock(m)) sys_thread_yield();
    return 0;
}
int __libcpp_mutex_unlock(__libcpp_mutex_t *m) {
    if (!m->depth || m->owner != guest_current_id()) return EPERM;
    if (!--m->depth) m->owner = 0;
    return 0;
}
bool __libcpp_recursive_mutex_trylock(__libcpp_mutex_t *m) {
    if (m->owner != guest_current_id()) return __libcpp_mutex_trylock(m);
    if (m->depth == UINT_MAX) return false;
    ++m->depth;
    return true;
}
int __libcpp_recursive_mutex_lock(__libcpp_mutex_t *m) {
    if (m->owner == guest_current_id() && m->depth == UINT_MAX) return EAGAIN;
    while (!__libcpp_recursive_mutex_trylock(m)) sys_thread_yield();
    return 0;
}

int __libcpp_condvar_timedwait(__libcpp_condvar_t *cv, __libcpp_mutex_t *m, timespec *deadline) {
    auto generation = *cv;
    int status = __libcpp_mutex_unlock(m);
    if (status) return status;
    while (*cv == generation) {
        if (deadline) {
            sys_date_t now;
            sys_date_get_now(&now);
            if (now.seconds > deadline->tv_sec ||
                (now.seconds == deadline->tv_sec && now.nanoseconds >= deadline->tv_nsec)) {
                status = ETIMEDOUT;
                break;
            }
        }
        sys_thread_yield();
    }
    __libcpp_mutex_lock(m);
    return status;
}
int __libcpp_condvar_wait(__libcpp_condvar_t *cv, __libcpp_mutex_t *m) {
    return __libcpp_condvar_timedwait(cv, m, nullptr);
}
int __libcpp_execute_once(unsigned *state, void (*function)()) {
    while (*state == 1) sys_thread_yield();
    if (*state != 2) {
        *state = 1;
        try { function(); }
        catch (...) { *state = 0; throw; }
        *state = 2;
    }
    return 0;
}

struct start_call { void *(*function)(void *); void *arg; };
static void run_thread(void *data) {
    auto call = *static_cast<start_call *>(data);
    free(data);
    call.function(call.arg);
}
int __libcpp_thread_create(void **thread, void *(*f)(void *), void *arg) {
    auto *call = static_cast<start_call *>(malloc(sizeof(start_call)));
    if (!call) return ENOMEM;
    *call = {f, arg};
    *thread = guest_thread_start(run_thread, call);
    if (*thread) return 0;
    free(call);
    return EAGAIN;
}
uintptr_t __libcpp_thread_get_current_id() { return guest_current_id(); }
uintptr_t __libcpp_thread_get_id(void *const *t) { return guest_thread_id(*t); }
int __libcpp_thread_join(void **t) {
    if (guest_current_id() == guest_thread_id(*t)) return EDEADLK;
    guest_thread_join(*t);
    return 0;
}
int __libcpp_thread_detach(void **t) { guest_thread_detach(*t); return 0; }
void __libcpp_thread_yield() { sys_thread_yield(); }
void __libcpp_thread_sleep_for(const chrono::nanoseconds &duration) {
    auto ms = chrono::ceil<chrono::milliseconds>(duration).count();
    while (ms > INT_MAX) { sys_sleep(INT_MAX); ms -= INT_MAX; }
    if (ms > 0) sys_sleep(static_cast<int>(ms));
}

struct __guest_tls_key { void (*destroy)(void *); };
struct key_value { __libcpp_tls_key key; void *value; key_value *next; };
static thread_local key_value *keys;
int __libcpp_tls_create(__libcpp_tls_key *key, void (*destroy)(void *)) {
    *key = static_cast<__libcpp_tls_key>(malloc(sizeof(**key)));
    if (!*key) return ENOMEM;
    (*key)->destroy = destroy;
    return 0;
}
void *__libcpp_tls_get(__libcpp_tls_key key) {
    for (auto *k = keys; k; k = k->next) if (k->key == key) return k->value;
    return nullptr;
}
int __libcpp_tls_set(__libcpp_tls_key key, void *value) {
    for (auto *k = keys; k; k = k->next) {
        if (k->key == key) { k->value = value; return 0; }
    }
    auto *node = static_cast<key_value *>(malloc(sizeof(key_value)));
    if (!node) return ENOMEM;
    *node = {key, value, keys};
    keys = node;
    return 0;
}
extern "C" void guest_release_thread_keys() {
    while (keys) {
        auto *node = keys;
        keys = node->next;
        if (node->value && node->key->destroy) node->key->destroy(node->value);
        free(node);
    }
}

chrono::system_clock::time_point chrono::system_clock::now() noexcept {
    sys_date_t now;
    sys_date_get_now(&now);
    return time_point(seconds(now.seconds) + duration_cast<duration>(nanoseconds(now.nanoseconds)));
}
time_t chrono::system_clock::to_time_t(const time_point &point) noexcept {
    return duration_cast<seconds>(point.time_since_epoch()).count();
}
chrono::system_clock::time_point chrono::system_clock::from_time_t(time_t time) noexcept {
    return time_point(seconds(time));
}
chrono::steady_clock::time_point chrono::steady_clock::now() noexcept {
    return time_point(milliseconds(sys_date_get_timestamp()));
}
_LIBCPP_END_NAMESPACE_STD
