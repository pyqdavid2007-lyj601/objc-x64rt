// SPDX-License-Identifier: MIT-0
#include <objc/runtime.h>
#include <runtime-sys/sys.h>
#include <string.h>
#include <unwind.h>

#ifdef OBJCXX_NATIVE_EXCEPTIONS
extern bool objcxx_exception_object(uint64_t cls, struct _Unwind_Exception *unwind, id *object);
extern void objcxx_enter_gnu_catch(struct _Unwind_Exception *unwind, id object);
#else
#define OBJC_EXCEPTION_CLASS UINT64_C(0x4e584f424a430000) /* NXOBJC */

struct exception {
  struct _Unwind_Exception unwind;
  id object;
};

static void free_exception(_Unwind_Reason_Code reason OBJC_UNUSED,
                           struct _Unwind_Exception *exception) {
  sys_free(exception);
}

void objc_exception_throw(id object) {
  struct exception *exception = sys_malloc(sizeof(*exception));
  if (!exception) {
    sys_panicf("Cannot allocate Objective-C exception");
    return;
  }
  *exception = (struct exception){
      .unwind = {.exception_class = OBJC_EXCEPTION_CLASS, .exception_cleanup = free_exception},
      .object = object,
  };
  _Unwind_Reason_Code reason = _Unwind_RaiseException(&exception->unwind);
  _Unwind_DeleteException(&exception->unwind);
  sys_panicf("Uncaught Objective-C exception (unwind status %d)", (int)reason);
}
#endif

/* Clang's ELF call-site table uses ULEB128; action records use SLEB128. */
static uintptr_t read_leb(const uint8_t **cursor, bool is_signed) {
  uintptr_t value = 0;
  unsigned shift = 0;
  uint8_t byte;
  do {
    byte = *(*cursor)++;
    value |= (uintptr_t)(byte & 0x7f) << shift;
    shift += 7;
  } while (byte & 0x80);
  if (is_signed && (byte & 0x40) && shift < sizeof(value) * 8)
    value |= UINTPTR_MAX << shift;
  return value;
}

enum { EH_ABSPTR = 0, EH_UDATA4 = 3, EH_SDATA4 = 11, EH_PCREL = 0x10,
       EH_INDIRECT = 0x80, EH_OMIT = 0xff };

static const char *catch_name(const uint8_t *types, uint8_t encoding, intptr_t index) {
  unsigned format = encoding & 0x0f;
  const uint8_t *entry = types - index * (format == EH_ABSPTR ? sizeof(uintptr_t) : 4);
  uintptr_t address;
  if (format == EH_ABSPTR) {
    memcpy(&address, entry, sizeof(address));
  } else {
    uint32_t word;
    memcpy(&word, entry, sizeof(word));
    address = format == EH_SDATA4 ? (uintptr_t)(intptr_t)(int32_t)word : word;
  }
  if (address && (encoding & EH_PCREL))
    address += (uintptr_t)entry;
  if (address && (encoding & EH_INDIRECT))
    memcpy(&address, (const void *)address, sizeof(address));
  return (const char *)address;
}

static intptr_t match_actions(const uint8_t *record, const uint8_t *types, uint8_t encoding,
                              const id *object, bool *cleanup) {
  while (record) {
    intptr_t index = (intptr_t)read_leb(&record, true);
    const uint8_t *next_base = record;
    intptr_t next = (intptr_t)read_leb(&record, true);
    if (!index)
      *cleanup = true;
    if (index > 0 && object) {
      const char *name = catch_name(types, encoding, index);
      if (!name || strcmp(name, "@id") == 0 ||
          object_isKindOfClass(*object, objc_lookupClass(name)))
        return index;
    }
    record = next ? next_base + next : NULL;
  }
  return 0;
}

_Unwind_Reason_Code __gnu_objc_personality_v0(int version, _Unwind_Action actions,
                                              uint64_t exception_class,
                                              struct _Unwind_Exception *unwind,
                                              struct _Unwind_Context *context) {
  const uint8_t *cursor = (const void *)_Unwind_GetLanguageSpecificData(context);
  if (!cursor)
    return _URC_CONTINUE_UNWIND;
  if (version != 1 || *cursor++ != EH_OMIT)
    return _URC_FATAL_PHASE1_ERROR;
  uint8_t encoding = *cursor++;
  const uint8_t *types = NULL;
  if (encoding != EH_OMIT) {
    unsigned format = encoding & 0x0f;
    unsigned base = encoding & 0x70;
    if ((format != EH_ABSPTR && format != EH_UDATA4 && format != EH_SDATA4) ||
        (base != 0 && base != EH_PCREL))
      return _URC_FATAL_PHASE1_ERROR;
    uintptr_t offset = read_leb(&cursor, false);
    types = cursor + offset;
  }
  if (*cursor++ != 1)
    return _URC_FATAL_PHASE1_ERROR;
  uintptr_t length = read_leb(&cursor, false);
  const uint8_t *end = cursor + length;
  uintptr_t region = _Unwind_GetRegionStart(context);
  uintptr_t pc = _Unwind_GetIP(context) - 1 - region;
  while (cursor < end) {
    uintptr_t start = read_leb(&cursor, false);
    uintptr_t size = read_leb(&cursor, false);
    uintptr_t landing = read_leb(&cursor, false);
    uintptr_t action = read_leb(&cursor, false);
    if (pc < start || pc - start >= size)
      continue;
    if (!landing)
      break;

    bool cleanup = !action;
    id object = nil;
#ifdef OBJCXX_NATIVE_EXCEPTIONS
    bool is_objc = objcxx_exception_object(exception_class, unwind, &object);
#else
    bool is_objc = exception_class == OBJC_EXCEPTION_CLASS;
    if (is_objc)
      object = ((struct exception *)unwind)->object;
#endif
    intptr_t selector = match_actions(action ? end + action - 1 : NULL,
                                      types, encoding, is_objc && !(actions & _UA_FORCE_UNWIND)
                                                           ? &object : NULL, &cleanup);
    if (actions & _UA_SEARCH_PHASE)
      return selector ? _URC_HANDLER_FOUND : _URC_CONTINUE_UNWIND;
    uintptr_t argument = (uintptr_t)unwind;
    if (actions & _UA_HANDLER_FRAME) {
      if (!selector)
        return _URC_FATAL_PHASE2_ERROR;
      /* GNU catches receive the object directly; cleanup pads resume the unwinder. */
      argument = (uintptr_t)object;
#ifdef OBJCXX_NATIVE_EXCEPTIONS
      objcxx_enter_gnu_catch(unwind, object);
#else
      _Unwind_DeleteException(unwind);
#endif
    } else if (!cleanup) {
      break;
    }
    _Unwind_SetGR(context, __builtin_eh_return_data_regno(0), argument);
    _Unwind_SetGR(context, __builtin_eh_return_data_regno(1), selector);
    _Unwind_SetIP(context, region + landing);
    return _URC_INSTALL_CONTEXT;
  }
  return _URC_CONTINUE_UNWIND;
}
