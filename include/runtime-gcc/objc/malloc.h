// SPDX-License-Identifier: Apache-2.0 AND MIT-0
// Modified by objc-x64rt.
/**
 * @file malloc.h
 * @brief Memory allocation functions for the Objective-C runtime.
 */
#pragma once
#include <stddef.h>

#ifdef __cplusplus
extern "C" {
#endif

/**
 * @brief Allocate memory for use by the Objective-C runtime.
 * @ingroup objc  
 * @param size The number of bytes to allocate.
 * @return A pointer to the allocated memory block, or NULL if allocation fails.
 */
void *objc_malloc(size_t size);
void *objc_malloc_aligned(size_t size, size_t alignment);

/**
 * @brief Free memory previously allocated by objc_malloc().
 * @ingroup objc  
 * @param ptr A pointer to the memory block to be deallocated.
 */
void objc_free(void *ptr);

#ifdef __cplusplus
}
#endif
