// SPDX-License-Identifier: MIT-0
#include <objc/runtime.h>
#include "cxa_exception.h"
#include "cxxabi.h"
#include "private_typeinfo.h"

extern "C" id objc_retain(id);
extern "C" void objc_release(id);
extern "C" id objc_retainAutorelease(id);

namespace {
struct ThrownObject {
    explicit ThrownObject(id value) : object(objc_retain(value)) {}
    ~ThrownObject() { objc_release(object); }
    id object;
};
}

// Clang emits two-word type_info instances for typed GNUstep Objective-C++ catches.
namespace gnustep::libobjc {
class __objc_class_type_info : public __cxxabiv1::__shim_type_info {
    bool can_catch(const __shim_type_info *thrown, void *&adjusted) const override;
};
}

extern const void *const objcxx_class_vtable[] asm("_ZTVN7gnustep7libobjc22__objc_class_type_infoE");
extern "C" const struct { const void *vptr; const char *name; } __objc_id_type_info =
    {objcxx_class_vtable + 2, "@id"};

bool gnustep::libobjc::__objc_class_type_info::can_catch(
        const __shim_type_info *thrown, void *&adjusted) const {
    if (static_cast<const std::type_info *>(thrown) != &typeid(ThrownObject))
        return false;
    id object = static_cast<ThrownObject *>(adjusted)->object;
    if (static_cast<const void *>(this) != &__objc_id_type_info &&
        !object_isKindOfClass(object, objc_lookupClass(name())))
        return false;
    adjusted = object;
    return true;
}

extern "C" void objc_exception_throw(id object) {
    throw ThrownObject(object);
}

extern "C" bool objcxx_exception_object(uint64_t cls, _Unwind_Exception *unwind, id *out) {
    using namespace __cxxabiv1;
    void *payload = unwind + 1;
    if (cls == kOurDependentExceptionClass)
        payload = (static_cast<__cxa_dependent_exception *>(payload) - 1)->primaryException;
    else if (cls != kOurExceptionClass)
        return false;
    if ((static_cast<__cxa_exception *>(payload) - 1)->exceptionType != &typeid(ThrownObject))
        return false;
    *out = static_cast<ThrownObject *>(payload)->object;
    return true;
}

extern "C" void objcxx_enter_gnu_catch(_Unwind_Exception *unwind, id object) {
    // A GNU .m landing pad receives id directly and emits no __cxa_end_catch.
    objc_retainAutorelease(object);
    __cxxabiv1::__cxa_begin_catch(unwind);
    __cxxabiv1::__cxa_end_catch();
}

extern "C" _Unwind_Reason_Code objcxx_resume_or_rethrow(_Unwind_Exception *unwind) {
    // GNUstep @finally begins a C++ catch, but emits a level-1 rethrow.
    // Balance the native handler count before its cleanup calls __cxa_end_catch.
    using namespace __cxxabiv1;
    auto *caught = __cxa_get_globals()->caughtExceptions;
    if (!unwind->private_1 && caught && &caught->unwindHeader == unwind)
        __cxa_rethrow();
    return _Unwind_Resume_or_Rethrow(unwind);
}

extern "C" _Unwind_Reason_Code __gxx_personality_v0(
    int, _Unwind_Action, uint64_t, _Unwind_Exception *, _Unwind_Context *);
extern "C" _Unwind_Reason_Code __gcc_personality_v0(
    int version, _Unwind_Action actions, uint64_t cls, _Unwind_Exception *unwind,
    _Unwind_Context *context) {
    // C cleanup landing pads use the same Itanium LSDA without typed handlers.
    return __gxx_personality_v0(version, actions, cls, unwind, context);
}
extern "C" _Unwind_Reason_Code __gnustep_objcxx_personality_v0(
    int version, _Unwind_Action actions, uint64_t cls, _Unwind_Exception *unwind,
    _Unwind_Context *context) {
    return __gxx_personality_v0(version, actions, cls, unwind, context);
}
