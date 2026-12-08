// SPDX-License-Identifier: Apache-2.0 AND MIT-0
// Modified by objc-x64rt.
#include "class.h"
#include <runtime-sys/sys.h>

void objc_enumerationMutation(id collection) {
  sys_panicf("%s mutated during enumeration", object_getClassName(collection));
}

static id nil_method(id receiver, SEL selector OBJC_UNUSED) { return receiver; }

static struct objc_selector initialize = {"initialize", NULL};
static struct objc_selector resolve_instance = {"resolveInstanceMethod:", NULL};
static struct objc_selector resolve_class = {"resolveClassMethod:", NULL};
static struct objc_selector forwarding = {"forwardingImplementationForSelector:", NULL};
#if defined(__x86_64__) && defined(__ELF__)
static struct objc_selector forwarding_target = {"forwardingTargetForSelector:", NULL};
extern id __objc_forward_target(id, SEL, ...);
extern bool __objc_is_selector_argument(const void *);
extern IMP objc_msg_lookup(id, SEL);

IMP __objc_forward_lookup(void **args) {
  /* In a direct call RSI points to a selector whose first word is an interned
     name. In an indirect aggregate return RSI points to self whose first word
     is a class. Stack arguments and the caller's result buffer stay in place. */
  size_t index = __objc_is_selector_argument(args[1]) ? 0 : 1;
  id receiver = args[index];
  SEL selector = args[index + 1];
  Method method = class_getInstanceMethod(receiver->isa, &forwarding_target);
  id (*get)(id, SEL, SEL) = (id (*)(id, SEL, SEL))method_getImplementation(method);
  id target = get(receiver, method_getName(method), selector);
  if (!target || target == receiver) {
    sys_panicf("No forwarding target for %s", sel_getName(selector));
    return NULL;
  }
  args[index] = target;
  return objc_msg_lookup(target, selector);
}
#endif

static void finish_initializing(Class *meta) {
  __atomic_fetch_and(&(*meta)->info, ~((unsigned long)objc_class_flag_initializing), __ATOMIC_RELEASE);
  objc_sync_exit((id)&(*meta)->info);
}

static void initialize_class(Class cls) {
  if (cls->superclass)
    initialize_class(cls->superclass);
  Class meta = cls->metaclass;
  if (__objc_flags(meta) & objc_class_flag_initialized)
    return;

  // A reentrant send by +initialize may proceed. Other threads wait for it.
  id lock = (id)&meta->info;
  objc_sync_enter(lock);
  if (!(__objc_flags(meta) & (objc_class_flag_initializing | objc_class_flag_initialized))) {
    __attribute__((cleanup(finish_initializing))) Class initializing = meta;
    __atomic_fetch_or(&meta->info, objc_class_flag_initializing, __ATOMIC_RELAXED);
    Method method = class_getInstanceMethod(meta, &initialize);
    if (method) {
      void (*call)(id, SEL) = (void (*)(id, SEL))method_getImplementation(method);
      call((id)cls, method_getName(method));
    }
    __atomic_fetch_or(&meta->info, objc_class_flag_initialized, __ATOMIC_RELEASE);
    return;
  }
  objc_sync_exit(lock);
}

static IMP lookup(id receiver, Class start, SEL selector) {
  BOOL class_message = (__objc_flags(receiver->isa) & objc_class_flag_meta) != 0;
  Class cls = class_message ? (Class)receiver : receiver->isa;
  initialize_class(cls);
  Method method = class_getInstanceMethod(start, selector);
  if (method)
    return method_getImplementation(method);

  SEL resolve = class_message ? &resolve_class : &resolve_instance;
  // A super send must install a missing method where its lookup starts.
  Class resolver_class = start;
  if (class_message && start)
    resolver_class = start == receiver->isa ? cls : objc_lookup_class(start->name);
  Method resolver = class_getClassMethod(resolver_class, resolve);
  if (resolver) {
    BOOL (*call)(id, SEL, SEL) = (BOOL (*)(id, SEL, SEL))method_getImplementation(resolver);
    call((id)resolver_class, method_getName(resolver), selector);
    method = class_getInstanceMethod(start, selector);
    if (method)
      return method_getImplementation(method);
  }

  Method forward = class_getInstanceMethod(receiver->isa, &forwarding);
  if (forward) {
    IMP (*call)(id, SEL, SEL) = (IMP (*)(id, SEL, SEL))method_getImplementation(forward);
    IMP imp = call(receiver, method_getName(forward), selector);
    if (imp)
      return imp;
  }
#if defined(__x86_64__) && defined(__ELF__)
  if (class_getInstanceMethod(receiver->isa, &forwarding_target))
    return __objc_forward_target;
#endif
  sys_panicf("Cannot send %c[%s %s]", class_message ? '+' : '-', cls->name, sel_getName(selector));
  return NULL;
}

IMP objc_msg_lookup(id receiver, SEL selector) {
  if (!receiver)
    return (IMP)nil_method;
  if (!receiver->isa) {
    sys_panicf("objc_msg_lookup: receiver has no class (%s)", sel_getName(selector));
    return NULL;
  }
  return lookup(receiver, receiver->isa, selector);
}

IMP objc_msg_lookup_super(struct objc_super *super, SEL selector) {
  return super && super->receiver ? lookup(super->receiver, super->superclass, selector)
                                  : (IMP)nil_method;
}

#if defined(__x86_64__) && defined(__ELF__)
IMP objc_msg_lookup_stret(id receiver, SEL selector) { return objc_msg_lookup(receiver, selector); }
IMP objc_msg_lookup_super_stret(struct objc_super *super, SEL selector) {
  return objc_msg_lookup_super(super, selector);
}
#endif

BOOL class_respondsToSelector(Class cls, SEL selector) {
  if (cls && !selector) {
    sys_panicf("class_respondsToSelector: SEL is NULL");
    return NO;
  }
  return class_getInstanceMethod(cls, selector) != NULL;
}

BOOL object_respondsToSelector(id object, SEL selector) {
  return class_respondsToSelector(object_getClass(object), selector);
}

BOOL class_metaclassRespondsToSelector(Class cls, SEL selector) {
  if (cls && !(__objc_flags(cls) & objc_class_flag_meta))
    cls = cls->metaclass;
  return class_respondsToSelector(cls, selector);
}
