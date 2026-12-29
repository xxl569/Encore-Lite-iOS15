// The crash reporters that apps bring along, from iOS 17.2 on.
//
// They ask for the app's exceptions with task_set_exception_ports. For a system program the kernel wants a kind of message without the
// program's own ports (EXCEPTION_IDENTITY_PROTECTED). Until iOS 17.1 it only notes other requests; since 17.2 it ends the program
// (xnu-10002.61.3, osfmk/kern/ipc_tt.c: set_exception_behavior_allowed), and an app patched on a jailbreak can count as one. Claude was
// gone at launch on 17.2.1. Here such a request does nothing, and is said to have worked, with no handlers there before: PLCrashReporter gives back
// the ports of those it is told of, also after an error, and the kernel ends an app that gives back what it never had (Microsoft Teams, 17.3.1).
// Reports that iOS writes are not affected.
//
// Only in the libraries for 17.2 and later (../build_compat.py). Requests that take a port away, or that the kernel accepts, go through.
#include <dlfcn.h>
#include <mach/mach.h>

#define OURS __attribute__((visibility("default")))

static void *systemFunction(const char *name) {
    static void *library;
    if (!library) library = dlopen("/usr/lib/system/libsystem_kernel.dylib", RTLD_LAZY | RTLD_NOLOAD);
    return dlsym(library ?: RTLD_NEXT, name);
}
static int refused(mach_port_t port, exception_behavior_t behavior) {
    return MACH_PORT_VALID(port) && (behavior & ~MACH_EXCEPTION_MASK) != EXCEPTION_IDENTITY_PROTECTED;
}

#define SET(name, target) \
OURS kern_return_t name(target who, exception_mask_t mask, mach_port_t port, exception_behavior_t behavior, thread_state_flavor_t flavor) { \
    static __typeof__(&name) system; \
    if (refused(port, behavior)) return KERN_SUCCESS; \
    if (!system) system = (__typeof__(&name))systemFunction(#name); \
    return system ? system(who, mask, port, behavior, flavor) : KERN_FAILURE; \
}
#define SWAP(name, target) \
OURS kern_return_t name(target who, exception_mask_t mask, mach_port_t port, exception_behavior_t behavior, thread_state_flavor_t flavor, \
                        exception_mask_array_t masks, mach_msg_type_number_t *count, exception_handler_array_t ports, \
                        exception_behavior_array_t behaviors, exception_flavor_array_t flavors) { \
    static __typeof__(&name) system; \
    if (refused(port, behavior)) { if (count) *count = 0; return KERN_SUCCESS; } \
    if (!system) system = (__typeof__(&name))systemFunction(#name); \
    return system ? system(who, mask, port, behavior, flavor, masks, count, ports, behaviors, flavors) : KERN_FAILURE; \
}
SET(task_set_exception_ports, task_t)
SET(thread_set_exception_ports, thread_act_t)
SWAP(task_swap_exception_ports, task_t)
SWAP(thread_swap_exception_ports, thread_act_t)
