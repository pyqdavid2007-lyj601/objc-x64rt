// SPDX-License-Identifier: Apache-2.0 AND MIT-0
// Modified by objc-x64rt.
#pragma once

#include "api.h"
#include <objc/objc.h>

///////////////////////////////////////////////////////////////////////////////////
// TYPES

typedef struct objc_protocol objc_protocol_t;

///////////////////////////////////////////////////////////////////////////////////
// METHODS

/*
 * Register a protocol in the Objective-C runtime.
 */
void __objc_protocol_register(objc_protocol_t *protocol);

/*
 * Register protocols from a list of protocols
 */
void __objc_protocol_list_register(struct objc_protocol_list *list);
