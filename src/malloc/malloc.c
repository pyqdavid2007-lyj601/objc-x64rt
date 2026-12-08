// SPDX-License-Identifier: Apache-2.0 AND MIT-0
// Modified by objc-x64rt.
#include <objc/objc.h>
#include <stdlib.h>

/*
 ** Allocate memory
 */
void* objc_malloc(size_t size) {
    return malloc(size);
}

void *objc_malloc_aligned(size_t size, size_t alignment) {
    if (!alignment || (alignment & (alignment - 1)) || size > SIZE_MAX - (alignment - 1))
        return NULL;
    if (alignment <= _Alignof(max_align_t)) return malloc(size);
#if defined(__x86_64__) && defined(__ELF__)
    return aligned_alloc(alignment, (size + alignment - 1) & ~(alignment - 1));
#else
    return NULL;
#endif
}

/*
 ** Free allocated memory
 */
void objc_free(void* ptr) {
    return free(ptr);
}
