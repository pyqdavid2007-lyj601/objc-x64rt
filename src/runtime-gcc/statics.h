// SPDX-License-Identifier: Apache-2.0 AND MIT-0
// Modified by objc-x64rt.
#pragma once

/*
 * Initializes the static instances for the Objective-C runtime.
 */
void __objc_statics_init();

/*
 * Registers static instances from the specified list.
 */
void __objc_statics_register(struct objc_static_instances_list* statics);

/*
 * Loads static instances from the specified list.
 * This function replaces class names with resolved class pointers
 * and returns NO while a referenced class is still unavailable.
 */
BOOL __objc_statics_load();
