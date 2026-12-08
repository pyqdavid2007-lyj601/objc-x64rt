// SPDX-License-Identifier: MIT-0
#include <errno.h>
#include <string.h>
#include <unistd.h>
#include <runtime-sys/thread.h>
#ifdef GUEST_MLIBC
_Thread_local int __mlibc_errno;
int *__errno_location(void) { return &__mlibc_errno; }
#else
static _Thread_local int guest_errno;
int *__errno_location(void) { return &guest_errno; }
char *strerror(int code) {
    switch (code) {
#define E(number, text) case number: return (char *)text;
#include "__strerror.h"
#undef E
    default: return "No error information";
    }
}
#endif

long sysconf(int name) {
    if (name == _SC_NPROCESSORS_ONLN || name == _SC_NPROCESSORS_CONF) return sys_thread_numcores();
    if (name == _SC_PAGESIZE) return 4096;
    errno = EINVAL;
    return -1;
}
