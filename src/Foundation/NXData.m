// SPDX-License-Identifier: Apache-2.0 AND MIT-0
// Modified by objc-x64rt.
#include "NXString+unicode.h"
#include <Foundation/Foundation.h>

@implementation NXData

/**
 * @brief Initializes a new empty NXData instance.
 */
- (id)init {
  self = [super init];
  if (self) {
    _data = NULL;
    _size = 0;
    _cap = 0;
  }
  return self;
}

/**
 * @brief Initializes a new NXData instance with a specified capacity.
 */
- (id)initWithCapacity:(size_t)capacity {
  self = [self init];
  if (!self) {
    return nil;
  }
  if (![self _setCapacity:capacity]) {
    [self release];
    return nil;
  }
  return self;
}

- (id)initTakingData:(CFData *)source {
  self = [super init];
  if (self) {
    CFData buffer = CFDataTake(source);
    _data = buffer.bytes;
    _size = buffer.length;
    _cap = buffer.capacity;
  }
  return self;
}

/**
 * @brief Initializes a new NXData instance with a string constant
 */
- (id)initWithString:(id<NXConstantStringProtocol>)aString {
  objc_assert(aString);

  size_t length = [aString length];
  return length ? [self initWithBytes:[aString cStr] size:length] : [self init];
}

/**
 * @brief Initializes a new NXData instance with bytes
 */
- (id)initWithBytes:(const void *)bytes size:(size_t)size {
  objc_assert(bytes);

  // Check size
  if (size == 0) {
    return [self init]; // Handle NULL/empty input gracefully
  }

  self = [self initWithCapacity:size];
  if (self && ![self appendBytes:bytes size:size]) {
    [self release];
    return nil;
  }
  return self;
}

/**
 * @brief Deallocates the NXData instance and frees allocated memory.
 */
- (void)dealloc {
  CFData buffer = {_data, _size, _cap};
  CFDataDestroy(&buffer);
  [super dealloc];
}

/**
 * @brief Return a new empty NXData instance.
 */
+ (NXData *)new {
  return [[[NXData alloc] init] autorelease];
}

/**
 * @brief Returns a new NXData instance with the specified capacity.
 */
+ (NXData *)dataWithCapacity:(size_t)capacity {
  return [[[NXData alloc] initWithCapacity:capacity] autorelease];
}

/**
 * @brief Returns a new NXData instance with a copy of the specified string.
 */
+ (NXData *)dataWithString:(id<NXConstantStringProtocol>)aString {
  return [[[NXData alloc] initWithString:aString] autorelease];
}

/**
 * @brief Returns a new NXData instance with a copy of the specified bytes.
 */
+ (NXData *)dataWithBytes:(const void *)bytes size:(size_t)size {
  return [[[NXData alloc] initWithBytes:bytes size:size] autorelease];
}

///////////////////////////////////////////////////////////////////////////////
// PRIVATE METHODS

- (BOOL)_setCapacity:(size_t)capacity {
  CFData buffer = {_data, _size, _cap};
  if (!CFDataSetCapacity(&buffer, capacity))
    return NO;
  _data = buffer.bytes;
  _cap = buffer.capacity;
  return YES;
}

///////////////////////////////////////////////////////////////////////////////
// PUBLIC METHODS

/**
 * @brief Returns the size of the data in bytes.
 */
- (size_t)size {
  return _size;
}

/**
 * @brief Returns the capacity of the data in bytes.
 */
- (size_t)capacity {
  return _cap;
}

/**
 * @brief Returns a pointer to the raw data bytes.
 */
- (const void *)bytes {
  return _data;
}

/**
 * @brief Creates a new NXData instance with a hash of the data.
 */
- (NXData *)hashWithAlgorithm:(NXHashAlgorithm)algorithm {
  // Initialize the hash context
  sys_hash_t ctx = sys_hash_init((sys_hash_algorithm_t)algorithm);
  size_t hash_size = sys_hash_size(&ctx);
  if (hash_size == 0) {
    return nil; // Invalid hash algorithm
  }

  // Create a new NXData instance to hold the hash
  NXData *hash = [[NXData alloc] initWithCapacity:hash_size];
  if (hash == nil) {
    return nil; // Memory allocation failed
  }

  // Compute the hash from this data
  bool success = true;
  if (_size > 0) {
    success = sys_hash_update(&ctx, _data, _size);
  }

  // Finalize the hash computation
  const uint8_t *hash_result = sys_hash_finalize(&ctx);
  if (success == false || hash_result == NULL) {
    [hash release];
    return nil; // Hashing failed
  }

  // Copy the hash data into the hash instance and set the size
  sys_memcpy(hash->_data, hash_result, hash_size);
  hash->_size = hash_size;

  // Return autoreleased hash instance
  return [hash autorelease];
}

/**
 * @brief Returns a hexadecimal string representation of the data.
 */
- (NXString *)hexString {
  static const char hexDigits[] = "0123456789ABCDEF";

  // Handle empty data case
  if (_size == 0 || _data == NULL) {
    return [NXString stringWithCString:""];
  }

  // Make a new mutable string with enough capacity, including the null
  // terminator
  NXString *result = [NXString stringWithCapacity:(_size * 2) + 1];
  if (result == nil) {
    return nil; // Handle memory allocation failure
  }

  // Get the buffer from the result string to write hex characters into,
  // since we've created a mutable string this shouldn't fail
  char *data = (char *)[result bytes];
  objc_assert(data);

  size_t i;
  size_t j = 0;
  for (i = 0; i < _size; i++) {
    char byte = ((char *)_data)[i];
    data[j++] = hexDigits[(byte >> 4) & 0x0F];
    data[j++] = hexDigits[byte & 0x0F];
  }
  data[j] = '\0';

  // Return the hex string
  return result;
}

/**
 * @brief Returns the capacity needed for the Base64 encoded string
 * representation of the data.
 */
- (size_t)base64Capacity {
  return ((_size + 2) / 3) * 4 + 1; // +1 for null terminator
}

/**
 * @brief Returns a Base64 encoded string representation of the data.
 */
- (NXString *)base64String {
  static const char b64_table[] =
      "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";

  // Handle empty data case
  if (_size == 0 || _data == NULL) {
    return [NXString stringWithCString:""];
  }

  // Calculate the required buffer size
  size_t cap = [self base64Capacity];

  // Create a new mutable string with enough capacity; the null terminator is
  // already included in the calculation
  NXString *result = [NXString stringWithCapacity:cap];
  if (result == NULL) {
    return nil; // Handle memory allocation failure
  }

  // Get the buffer and cast data properly
  char *output = (char *)[result bytes];
  const uint8_t *input = (const uint8_t *)_data;
  objc_assert(output);

  // Process complete 3-byte groups
  size_t i;
  size_t j = 0;
  for (i = 0; i + 2 < _size; i += 3) {
    uint32_t bits = (input[i] << 16) | (input[i + 1] << 8) | input[i + 2];
    output[j++] = b64_table[(bits >> 18) & 0x3f];
    output[j++] = b64_table[(bits >> 12) & 0x3f];
    output[j++] = b64_table[(bits >> 6) & 0x3f];
    output[j++] = b64_table[bits & 0x3f];
  }

  // Handle remaining bytes (1 or 2)
  if (i < _size) {
    uint32_t bits = input[i] << 16;
    if (i + 1 < _size) {
      bits |= input[i + 1] << 8;
    }
    output[j++] = b64_table[(bits >> 18) & 0x3f];
    output[j++] = b64_table[(bits >> 12) & 0x3f];
    if (i + 1 < _size) {
      output[j++] = b64_table[(bits >> 6) & 0x3f];
      output[j++] = '=';
    } else {
      output[j++] = '=';
      output[j++] = '=';
    }
  }
  output[j] = '\0';

  // Return the Base64 encoded string
  return result;
}

/**
 * @brief Prints a hexdump representation of the data to the console.
 */
- (void)dump {
  if (_size == 0) {
    sys_printf("No data to dump.\n");
    return;
  }

  // Get data
  uint8_t *data = (uint8_t *)_data;
  objc_assert(data);

  size_t i, j;
  for (i = 0; i < _size; i += 16) {
    // Print the address
    sys_printf("%p  ", (void *)(data + i));

    // Print hex values
    for (j = 0; j < 16; j++) {
      if (i + j < _size)
        sys_printf("%02x ", data[i + j]);
      else
        sys_printf("   "); // Padding for incomplete lines

      // Extra space after 8 bytes for readability
      if (j == 7)
        sys_printf(" ");
    }

    // Print ASCII representation
    sys_printf(" |");
    for (j = 0; j < 16; j++) {
      if (i + j < _size) {
        sys_printf("%c", _char_toPrintable(data[i + j]));
      } else {
        sys_printf(" "); // Padding for incomplete lines
      }
    }
    sys_printf("|\n");
  }
}

/**
 * @brief Appends a string to the data, not including the null terminator.
 */
- (BOOL)appendString:(id<NXConstantStringProtocol>)aString {
  objc_assert(aString);
  size_t length = [aString length];
  if (length == 0) {
    return YES; // Nothing to append, return success
  }

  return [self appendBytes:[aString cStr] size:length];
}

/**
 * @brief Appends raw bytes to the data.
 */
- (BOOL)appendBytes:(const void *)bytes size:(size_t)size {
  objc_assert(bytes);
  CFData buffer = {_data, _size, _cap};
  if (!CFDataAppendBytes(&buffer, bytes, size))
    return NO;
  _data = buffer.bytes;
  _size = buffer.length;
  _cap = buffer.capacity;
  return YES;
}

/**
 * @brief Appends another NXData instance to this data, by copying its
 * contents.
 */
- (BOOL)appendData:(NXData *)data {
  objc_assert(data);
  size_t size = [data size];
  if (size == 0) {
    return YES; // Nothing to append, return success
  }

  return [self appendBytes:[data bytes] size:size];
}

///////////////////////////////////////////////////////////////////////////////
// OBJECT PROTOCOL METHODS

- (BOOL)isEqual:(id)anObject {
  if (self == anObject) {
    return YES; // Same instance
  }
  if (anObject == nil ||
      object_isKindOfClass(anObject, object_getClass(self)) == NO) {
    return NO; // Not the same class
  }
  NXData *other = (NXData *)anObject;
  if (_size != other->_size) {
    return NO; // Different sizes
  }
  // Compare the data bytes
  return sys_memcmp(_data, other->_data, _size) == 0;
}

///////////////////////////////////////////////////////////////////////////////
// JSON PROTOCOL METHODS

/**
 * @brief Determines the approximate capacity of the JSON representation,
 * which is encoded as a base64 string.
 */
- (size_t)JSONBytes {
  return [self base64Capacity];
}

/**
 * @brief Return the base64 encoded JSON string representation of the data.
 */
- (NXString *)JSONString {
  return [self base64String];
}

@end
