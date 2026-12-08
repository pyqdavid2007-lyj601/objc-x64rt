// SPDX-License-Identifier: Apache-2.0 AND MIT-0
// Modified by objc-x64rt.
#include <Foundation/Foundation.h>
#include "owned.h"
#include <runtime-sys/sys.h>
#include <string.h>
#include <CoreFoundation/CFValue.h>

#define DEFAULT_MAP_CAPACITY 32

static BOOL valid_key(id key) {
  return [key conformsTo:@protocol(NXConstantStringProtocol)] || [key conformsTo:@protocol(NXHashing)];
}

///////////////////////////////////////////////////////////////////////////////
// FORWARD DECLARATIONS

///////////////////////////////////////////////////////////////////////////////
// PRIVATE FUNCTIONS

/**
 * @brief Key comparison function for NXMap - compares Objective-C string
 * objects
 */
static bool _nxmap_keyequals(void *keyptr, void *other_keyptr) {
  id<NXConstantStringProtocol> key1 = (id)keyptr;
  id<NXConstantStringProtocol> key2 = (id)other_keyptr;

  if (key1 == key2) {
    return true; // Same object
  }

  BOOL text1 = [(id)key1 conformsTo:@protocol(NXConstantStringProtocol)];
  BOOL text2 = [(id)key2 conformsTo:@protocol(NXConstantStringProtocol)];
  if (text1 != text2) return false;
  if (!text1) return [(id)key1 isEqual:key2];
  const char *str1 = [key1 cStr];
  const char *str2 = [key2 cStr];

  // Handle NULL string cases
  if (str1 == NULL && str2 == NULL) {
    return true;
  }
  if (str1 == NULL || str2 == NULL) {
    return false;
  }

  return CFStringEqual((CFStringView){str1, [key1 length]}, (CFStringView){str2, [key2 length]});
}

/**
 * @brief Hash function for NXMap - uses the C string content
 */
static uintptr_t _nxmap_hash(id key) {
  if (![key conformsTo:@protocol(NXConstantStringProtocol)]) return [(id<NXHashing>)key hash];
  const char *str = [key cStr];
  // Handle NULL string case
  if (str == NULL) {
    return 0; // Default hash for NULL strings
  }
  return CFStringHash((CFStringView){str, [key length]});
}

@implementation NXMap

///////////////////////////////////////////////////////////////////////////////
// LIFECYCLE

/**
 * @brief Initializes a new empty map with a default capacity.
 */
- (id)initWithCapacity:(size_t)capacity {
  self = [super init];
  if (self == nil) {
    return nil;
  }

  // Ensure minimum capacity of 1 for hash table
  if (capacity == 0) {
    capacity = 1;
  }

  // Allocate memory for the map data, and release if allocation fails
  _data = sys_hashtable_init(capacity, _nxmap_keyequals);
  if (_data == nil) {
    [self release];
    self = nil;
  } else {
    _count = 0;
    _capacity = capacity;
  }

  // Return self
  return self;
}

/**
 * @brief Initializes a new NXMap instance with the default capacity.
 */
- (id)init {
  return [self initWithCapacity:DEFAULT_MAP_CAPACITY];
}

- (void)dealloc {
  if (_data != nil) {
    // First, iterate through all objects and release them
    sys_hashtable_iterator_t iter = {0};
    sys_hashtable_iterator_t *iterptr = &iter;
    sys_hashtable_entry_t *entry;

    while ((entry = sys_hashtable_iterator_next(_data, &iterptr))) {
      objc_assert(entry->value);
      // Release both the key and value objects
      [(id)entry->keyptr release];
      [(id)entry->value release];
    }

    // Now free the hash table
    sys_hashtable_finalize(_data);
  }

  // Call superclass dealloc
  [super dealloc];
}

/**
 * @brief Returns a new empty map with the default capacity.
 */
+ (NXMap *)new {
  return [[[NXMap alloc] init] autorelease];
}

/**
 * @brief Returns a new empty map with the specified capacity.
 */
+ (NXMap *)mapWithCapacity:(size_t)capacity {
  return [[[NXMap alloc] initWithCapacity:capacity] autorelease];
}

+ (NXMap *)dictionaryWithObjects:(const id *)objects forKeys:(const id *)keys
                          count:(size_t)count {
  NX_OWNED id map = [[self alloc] initWithCapacity:count];
  for (size_t i = 0; i < count; ++i) {
    if (!objects[i] || !valid_key(keys[i]) ||
        ![map setObject:objects[i] forKey:keys[i]]) {
      return nil;
    }
  }
  return [nx_take_local(&map) autorelease];
}

/**
 * @brief Creates and returns a new NXMap initialized with alternating objects
 * and keys.
 */
+ (NXMap *)mapWithObjectsAndKeys:(id)firstObject,
                                 ... OBJC_REQUIRES_NIL_TERMINATION {
  // Empty map case
  if (firstObject == nil) {
    return [NXMap new];
  }

  // Count the number of object-key pairs, and validate the keys
  va_list args;
  va_start(args, firstObject);
  size_t pairCount = 0;
  id currentArg = firstObject;
  while (currentArg != nil) {
    // Get the key for this object
    id keyArg = va_arg(args, id);
    if (keyArg == nil) {
      // Odd number of arguments - missing key for the last object
      va_end(args);
      return nil;
    }
    if (!valid_key(keyArg)) {
      // Key doesn't conform to required protocol
      va_end(args);
      return nil;
    }
    pairCount++;
    // Get the next object (or nil to terminate)
    currentArg = va_arg(args, id);
  }
  va_end(args);

  // Create the new map with capacity for the pairs
  NX_OWNED id map = [[NXMap alloc] initWithCapacity:pairCount];
  if (map == nil) {
    return nil;
  }

  // Now iterate again to add the object-key pairs
  va_start(args, firstObject);
  id currentObject = firstObject;
  size_t i;
  for (i = 0; i < pairCount; i++) {
    // Get the key for this object
    id key = va_arg(args, id);
    if (key == nil) {
      // This shouldn't happen if first pass was correct, but safety check
      va_end(args);
      return nil;
    }

    if ([map setObject:currentObject forKey:key] == NO) {
      va_end(args);
      return nil;
    }

    // Get the next object (or nil if we're done)
    currentObject = va_arg(args, id);
  }
  va_end(args);

  return [nx_take_local(&map) autorelease];
}

/**
 * @brief Creates and returns a new NXMap initialized with objects from one
 * array and corresponding keys from another array.
 */
+ (NXMap *)mapWithObjects:(NXArray *)objects forKeys:(NXArray *)keys {
  // Check for nil arrays
  if (objects == nil || keys == nil) {
    return nil;
  }

  // Check for count mismatch
  unsigned int objectCount = [objects count];
  if (objectCount != [keys count]) {
    return nil;
  }

  // Handle empty arrays case - return empty map
  if (objectCount == 0) {
    return [NXMap new];
  }

  // Create the new map with the required capacity
  NX_OWNED id map = [[NXMap alloc] initWithCapacity:objectCount];
  if (map == nil) {
    return nil;
  }

  // Iterate through the arrays and set objects for keys
  unsigned int i;
  for (i = 0; i < objectCount; i++) {
    id object = [objects objectAtIndex:i];
    id key = [keys objectAtIndex:i];

    // Validate object and key
    if (object == nil || key == nil ||
        !valid_key(key) ||
        [key conformsTo:@protocol(RetainProtocol)] == NO) {
      return nil;
    }

    // Set the object for the key
    if ([map setObject:object forKey:key] == NO) {
      return nil;
    }
  }

  return [nx_take_local(&map) autorelease];
}

///////////////////////////////////////////////////////////////////////////////
// PROPERTIES

/**
 * @brief Returns the number of elements in the map.
 */
- (unsigned int)count {
  return _count;
}

- (unsigned long)countByEnumeratingWithState:(NXFastEnumerationState *)state
                                     objects:(id *)buffer
                                       count:(unsigned long)count {
  sys_hashtable_iterator_t iter = {0};
  _Static_assert(sizeof(iter) <= 4 * sizeof(unsigned long), "iterator exceeds enumeration state");
  if (!state->state) {
    state->mutationsPtr = &_mutations;
    state->extra[4] = _mutations;
  } else {
    if (state->extra[4] != _mutations)
      objc_enumerationMutation(self);
    memcpy(&iter, state->extra, sizeof(iter));
  }
  sys_hashtable_iterator_t *cursor = &iter;
  state->itemsPtr = buffer;
  unsigned long n = 0;
  while (n < count && state->state < _count) {
    sys_hashtable_entry_t *entry = sys_hashtable_iterator_next(_data, &cursor);
    if (!entry)
      break;
    buffer[n++] = entry->keyptr;
    ++state->state;
  }
  memcpy(state->extra, &iter, sizeof(iter));
  return n;
}

/**
 * @brief Returns the capacity of the map.
 *
 * This is the maximum number of elements the map can hold before resizing.
 */
- (size_t)capacity {
  if (_data == nil) {
    return 0; // No data means no capacity
  }
  return sys_hashtable_capacity(_data);
}

/**
 * @brief Returns an array containing all keys stored in the map.
 */
- (NXArray *)allKeys {
  if (_data == nil || _count == 0) {
    return [NXArray new]; // Return empty array if no data
  }

  // Create an array to hold the keys
  NXArray *keys = [[NXArray alloc] initWithCapacity:_count];
  if (keys == nil) {
    return nil; // Allocation failed, return nil
  }

  // Iterate through the hashtable and collect keys
  sys_hashtable_iterator_t iter = {0};
  sys_hashtable_iterator_t *iterptr = &iter;
  sys_hashtable_entry_t *entry;
  while ((entry = sys_hashtable_iterator_next(_data, &iterptr))) {
    id key = (id)entry->keyptr;
    objc_assert(key);
    if ([keys append:key] == NO) {
      [keys release]; // Release on failure
      return nil;     // Allocation failed, return nil
    }
  }

  return [keys autorelease];
}

/**
 * @brief Returns an array containing all objects stored in the map.
 */
- (NXArray *)allObjects {
  if (_data == nil || _count == 0) {
    return [NXArray new]; // Return empty array if no data
  }

  // Create an array to hold the objects
  NXArray *objects = [[NXArray alloc] initWithCapacity:_count];
  if (objects == nil) {
    return nil; // Allocation failed, return nil
  }

  // Iterate through the hashtable and collect objects
  sys_hashtable_iterator_t iter = {0};
  sys_hashtable_iterator_t *iterptr = &iter;
  sys_hashtable_entry_t *entry;
  while ((entry = sys_hashtable_iterator_next(_data, &iterptr))) {
    id object = (id)entry->value;
    objc_assert(object);
    if ([objects append:object] == NO) {
      [objects release]; // Release on failure
      return nil;        // Allocation failed, return nil
    }
  }

  return [objects autorelease];
}

///////////////////////////////////////////////////////////////////////////////
// METHODS

/**
 * @brief Resets the map by re-creating the internal data structure.
 * This effectively clears all key-value pairs.
 */
- (void)removeAllObjects {
  if (_data == nil) {
    return;
  }
  if (_count)
    ++_mutations;

  // First, iterate through all objects and release them
  sys_hashtable_iterator_t iter = {0};
  sys_hashtable_iterator_t *iterptr = &iter;
  sys_hashtable_entry_t *entry;
  while ((entry = sys_hashtable_iterator_next(_data, &iterptr))) {
    objc_assert(entry->value);
    // Release both the key and value objects
    [(id)entry->keyptr release];
    [(id)entry->value release];
  }

  // Now free the hash table
  sys_hashtable_finalize(_data);
  _count = 0;

  // Now create a new hash table with the same capacity
  _data = sys_hashtable_init(_capacity, _nxmap_keyequals);
  objc_assert(_data);
}

- (BOOL)setObject:(id)anObject
           forKey:(id)key {
  objc_assert(anObject);
  objc_assert(key);

  // Check if map is in valid state
  if (_data == nil) {
    return NO; // Map is in invalid state
  }

  // Prevent direct self-reference
  if (anObject == self) {
    return NO;
  }

  // Prevent circular references: if the object being added is a collection
  // that already contains this map (directly or indirectly), reject it to
  // avoid infinite recursion during operations like containsObject: or dealloc
  if ([anObject conformsTo:@protocol(CollectionProtocol)] &&
      [(id<CollectionProtocol>)anObject containsObject:self]) {
    return NO;
  }

  // Use the generic hashtable functions with the key object as the key
  uintptr_t hash = _nxmap_hash(key);
  sys_hashtable_entry_t *entry = sys_hashtable_get_key(_data, hash, key);
  if (entry && entry->value == (uintptr_t)anObject) return YES;
  NX_OWNED id value = [anObject retain];
  if (!value) return NO;
  if (entry) {
    id old = (id)entry->value;
    entry->value = (uintptr_t)nx_take_local(&value);
    ++_mutations;
    [old release];
    return YES;
  }
  NX_OWNED id ownedKey = [key retain];
  if (!ownedKey) return NO;
  entry = sys_hashtable_put(_data, hash, ownedKey, NULL);
  if (!entry) return NO;
  entry->keyptr = nx_take_local(&ownedKey);
  entry->value = (uintptr_t)nx_take_local(&value);
  ++_count;
  ++_mutations;
  return YES;
}

- (id)objectForKey:(id)key {
  objc_assert(key);

  // Check if map is in valid state
  if (_data == nil) {
    return nil; // Map is in invalid state
  }

  // Use the generic hashtable function to find the entry
  uintptr_t hash = _nxmap_hash(key);
  sys_hashtable_entry_t *entry =
      sys_hashtable_get_key(_data, hash, (void *)key);
  if (entry == NULL) {
    return nil; // Key not found
  }

  // Return the found object
  return (id)entry->value;
}

- (BOOL)removeObjectForKey:(id)key {
  objc_assert(key);

  // Check if map is in valid state
  if (_data == nil) {
    return NO; // Map is in invalid state
  }

  // Use the generic hashtable function to find and delete the entry
  uintptr_t hash = _nxmap_hash(key);
  sys_hashtable_entry_t *entry =
      sys_hashtable_delete_key(_data, hash, (void *)key);
  if (entry == NULL) {
    return NO; // Key not found
  }

  // Release both the key and value objects, decrement count
  [(id)entry->keyptr release];
  [(id)entry->value release];

  // Clear the slot now that we've released the objects to prevent reuse
  // confusion
  entry->keyptr = NULL;
  entry->value = 0;

  // Decrement the count
  _count--;
  ++_mutations;

  // Successfully removed the object
  return YES;
}

- (id)objectForKeyedSubscript:(id)key {
  return [self objectForKey:key];
}

- (void)setObject:(id)object forKeyedSubscript:(id)key {
  if (object)
    [self setObject:object forKey:key];
  else
    [self removeObjectForKey:key];
}

///////////////////////////////////////////////////////////////////////////////
// METHODS - COLLECTION PROTOCOL

- (BOOL)containsObject:(id)anObject {
  objc_assert(anObject);

  // Check if map is in valid state
  if (_data == nil || _count == 0) {
    return NO;
  }

  // Iterate through the map to check if any value matches the given object
  sys_hashtable_iterator_t iter = {0};
  sys_hashtable_iterator_t *iterptr = &iter;
  sys_hashtable_entry_t *entry;
  while ((entry = sys_hashtable_iterator_next(_data, &iterptr))) {
    id obj = (id)entry->value;
    objc_assert(obj);

    // Check for exact object identity first
    if (obj == anObject) {
      return YES;
    }

    // If the object conforms to CollectionProtocol, recursively check it
    if ([obj conformsTo:@protocol(CollectionProtocol)]) {
      if ([obj containsObject:anObject]) {
        return YES; // Found in nested collection
      }
    }
  }

  return NO; // Object not found in map values or nested collections
}

///////////////////////////////////////////////////////////////////////////////
// METHODS - JSON PROTOCOL

/**
 * @brief Convert an object to the number of bytes required for its JSON
 */
+ (size_t)_jsonbytes_for_object:(id)anObject {
  objc_assert(anObject);

  // Use JSONProtocol if available
  if ([anObject conformsTo:@protocol(JSONProtocol)]) {
    return [anObject JSONBytes];
  }

  // Else we use the description method
  return [[NXString stringWithString:[anObject description]] JSONBytes];
}

/**
 * @brief Convert an object to the number of bytes required for its JSON
 */
+ (NXString *)_json_for_object:(id)anObject {
  objc_assert(anObject);

  // Use JSONProtocol if available
  if ([anObject conformsTo:@protocol(JSONProtocol)]) {
    return [anObject JSONString];
  }

  // Else we use the description method
  return [[NXString stringWithString:[anObject description]] JSONString];
}

/**
 * @brief Returns the appropriate capacity for the JSON
 * representation of the instance.
 */
- (size_t)JSONBytes {
  size_t count = 2; // For the opening and closing braces

  sys_hashtable_iterator_t iter = {0};
  sys_hashtable_iterator_t *iterptr = &iter;
  sys_hashtable_entry_t *entry;
  while ((entry = sys_hashtable_iterator_next(_data, &iterptr))) {
    id key = (id)entry->keyptr;
    id value = (id)entry->value;
    objc_assert(key);
    objc_assert(value);
    count += [NXMap _jsonbytes_for_object:key];
    count += [NXMap _jsonbytes_for_object:value];
    count += 4; // For the colon, comma and space
  }

  return count;
}

/**
 * @brief Returns a JSON representation of the instance.
 */
- (NXString *)JSONString {
  // Handle empty map or invalid state
  if (_data == nil || _count == 0) {
    return [NXString stringWithString:@"{}"];
  }

  // Create string with calculated capacity
  NXString *json = [NXString stringWithCapacity:[self JSONBytes] + 1];
  if (json == nil) {
    return nil; // Allocation failed
  }

  [json appendCString:"{"];

  sys_hashtable_iterator_t iter = {0};
  sys_hashtable_iterator_t *iterptr = &iter;
  sys_hashtable_entry_t *entry;
  BOOL firstElement = YES;

  while ((entry = sys_hashtable_iterator_next(_data, &iterptr))) {
    id key = (id)entry->keyptr;
    objc_assert(key);
    id value = (id)entry->value;
    objc_assert(value);

    // Add comma separator if not the first element
    if (!firstElement) {
      [json appendCString:", "];
    }
    firstElement = NO;

    // Add key-value pair: "key": value
    NXString *keyJSON = [key conformsTo:@protocol(NXConstantStringProtocol)]
                            ? [NXMap _json_for_object:key] : [[key description] JSONString];
    NXString *valueJSON = [NXMap _json_for_object:value];
    if (keyJSON == nil || valueJSON == nil) {
      return nil; // JSON conversion failed
    }

    // Append key and value to JSON string
    [json append:keyJSON];
    [json appendCString:": "];
    [json append:valueJSON];
  }

  // Append closing brace
  [json appendCString:"}"];

  // Return success
  return json;
}

@end
