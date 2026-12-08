// SPDX-License-Identifier: MIT-0
#include <runtime-sys/sys.h>
#include <stdlib.h>

struct block {
    size_t size;
    struct block *next;
    bool free;
} __attribute__((aligned(16)));
extern uint8_t __heap_start[], __heap_end[];
static struct block *first;

void *aligned_alloc(size_t alignment, size_t size) {
    size_t capacity = (uintptr_t)__heap_end - (uintptr_t)__heap_start;
    if (!alignment || (alignment & (alignment - 1)) || alignment > capacity)
        return NULL;
    if (capacity < sizeof(struct block) || size > capacity - sizeof(struct block)) return NULL;
    if (alignment < 16) alignment = 16;
    size = ((size ? size : 1) + 15) & ~(size_t)15;
    if (!first) {
        first = (void *)__heap_start;
        *first = (struct block){capacity - sizeof(*first), NULL, true};
    }
    for (struct block *b = first; b; b = b->next) {
        if (!b->free || b->size < size) continue;
        uintptr_t start = (uintptr_t)(b + 1);
        size_t prefix = -start & (alignment - 1);
        if (prefix && prefix < sizeof(*b) + 16) {
            uintptr_t aligned = (start + sizeof(*b) + 16 + alignment - 1) & ~(alignment - 1);
            prefix = aligned - start;
        }
        if (prefix > b->size - size) continue;
        if (prefix) {
            struct block *aligned = (struct block *)(start + prefix) - 1;
            *aligned = (struct block){b->size - prefix, b->next, true};
            b->size = prefix - sizeof(*b);
            b->next = aligned;
            b = aligned;
        }
        if (b->size >= size + sizeof(*b) + 16) {
            struct block *rest = (void *)((uint8_t *)(b + 1) + size);
            *rest = (struct block){b->size - size - sizeof(*b), b->next, true};
            b->next = rest;
            b->size = size;
        }
        b->free = false;
        return b + 1;
    }
    return NULL;
}
void *malloc(size_t size) { return aligned_alloc(16, size); }
void free(void *ptr) {
    if (!ptr) return;
    struct block *b = (struct block *)ptr - 1;
    if (b->free) sys_panicf("double free");
    b->free = true;
    for (struct block *p = first; p && p->next;) {
        if (p->free && p->next->free) {
            p->size += sizeof(*p) + p->next->size;
            p->next = p->next->next;
        } else p = p->next;
    }
}
