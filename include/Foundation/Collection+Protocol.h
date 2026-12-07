// SPDX-License-Identifier: Apache-2.0 AND MIT-0
// Modified by objc-x64rt.
/**
 * @file Collection+Protocol.h
 * @brief Defines a protocol that adds collection methods for an Object.
 */
#pragma once

#ifdef __clang__
typedef __unsafe_unretained id NXEnumerationItem;
#else
typedef id NXEnumerationItem;
#endif

typedef struct {
  unsigned long state;
  NXEnumerationItem *itemsPtr;
  unsigned long *mutationsPtr;
  unsigned long extra[5];
} NXFastEnumerationState;

@protocol NXFastEnumeration
- (unsigned long)countByEnumeratingWithState:(NXFastEnumerationState *)state
                                     objects:(NXEnumerationItem *)buffer
                                       count:(unsigned long)count;
@end

/**
 * @protocol CollectionProtocol
 * @ingroup Foundation
 * @brief A protocol that defines collection methods for an Object.
 * @headerfile Collection+Protocol.h Foundation/Foundation.h
 */
@protocol CollectionProtocol
@required

/**
 * @brief Returns the number of elements in the collection.
 * @return The number of elements in the collection.
 */
- (unsigned int)count;

/**
 * @brief Returns YES if the collection contains the specified object.
 * @param object The object to check for containment.
 * @return YES if the collection contains the specified object, NO otherwise.
 */
- (BOOL)containsObject:(id)object;

@end
