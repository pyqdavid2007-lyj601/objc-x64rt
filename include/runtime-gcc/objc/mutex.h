// SPDX-License-Identifier: Apache-2.0 AND MIT-0
// Modified by objc-x64rt.
/**
 * @file mutex.h
 * @brief Object synchronization and locking functions for the Objective-C
 * runtime.
 */
#pragma once
#include "runtime.h"

#ifdef __cplusplus
extern "C" {
#endif

/**
 * @brief Acquire a lock on the specified object for thread synchronization.
 * @ingroup objc   
 * @param obj The object to lock. Must not be nil.
 * @return 0 on success, or a non-zero error code on failure.
 */
int objc_sync_enter(id obj);

/**
 * @brief Release a lock on the specified object.
 * @ingroup objc   
 * @param obj The object to unlock. Must be the same object passed to
 * objc_sync_enter().
 * @return 0 on success, or a non-zero error code on failure.
 */
int objc_sync_exit(id obj);

#ifdef __cplusplus
}
#endif
