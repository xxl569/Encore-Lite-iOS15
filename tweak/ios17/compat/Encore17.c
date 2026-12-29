// Small pieces EncoreApps17 needs beside the shared sources.
#include <stddef.h>
#include <stdint.h>

// Swift 6 names this in the unwind tables of its functions. A foreign exception passing through is not caught there:
// the search goes on (_URC_CONTINUE_UNWIND).
int encoreExceptionPersonality(int version, int actions, uint64_t kind, void *exception, void *context) __asm__("__swift_exceptionPersonality");
__attribute__((visibility("default"))) int encoreExceptionPersonality(int version, int actions, uint64_t kind, void *exception, void *context) { return 8; }

// Only the ported SwiftUI of EncoreModern has these slots (shims/modern/runtime/ModernImages.c).
struct mach_header;
__attribute__((visibility("hidden"))) void encoreRegisterSelectorSlots(const struct mach_header *mh, intptr_t slide) {}

// For shims/mobile/ActivityKitRequest.s: Activity.request(attributes:content:pushType:), which every iOS 17 has.
#include <dlfcn.h>
__attribute__((visibility("hidden"))) const void *encore_activity_request(void) {
    static const void *found;
    if (!found) {
        void *kit = dlopen("/System/Library/Frameworks/ActivityKit.framework/ActivityKit", RTLD_LAZY);
        found = kit ? dlsym(kit, "$s11ActivityKit0A0C7request10attributes7content8pushTypeACyxGx_AA0A7ContentVy0H5StateQzGAA04PushG0VSgtKFZ") : NULL;
    }
    return found;
}

// For shims/older16/LimitedAvailability.swift: the value of a SwiftUI attribute.
__attribute__((visibility("hidden"))) const void *encore_graph_value(unsigned attribute, const void *type) {
    typedef struct { const void *value; _Bool changed; } Value;
    static Value (*get)(unsigned, unsigned, const void *);
    if (!get) get = (Value (*)(unsigned, unsigned, const void *))dlsym(RTLD_DEFAULT, "AGGraphGetValue");
    return get ? get(attribute, 0, type).value : NULL;
}
