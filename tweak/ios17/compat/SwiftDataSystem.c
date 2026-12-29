// The system's Schema.PropertyMetadata.init, for the one in SwiftData17.swift, which has the same name.
#include <dlfcn.h>
__attribute__((visibility("hidden"), used)) void *encoreFindPropertyMetadata(void) {
    static void *found;
    if (!found) {
        void *framework = dlopen("/System/Library/Frameworks/SwiftData.framework/SwiftData", RTLD_LAZY);
        found = dlsym(framework, "$s9SwiftData6SchemaC16PropertyMetadataV4name7keypath12defaultValue8metadataAESS_s10AnyKeyPathCypSgAA0cD0_pSgtcfC");
    }
    return found;
}
// Swift's convention: arguments in x0 to x7, the result's address in x8, self and error in x20 and x21.
__attribute__((naked, visibility("hidden"))) void encore_system_property_metadata(void) {
    __asm__("stp x29, x30, [sp, #-96]!\n mov x29, sp\n stp x0, x1, [sp, #16]\n stp x2, x3, [sp, #32]\n stp x4, x5, [sp, #48]\n"
            "stp x6, x7, [sp, #64]\n str x8, [sp, #80]\n bl _encoreFindPropertyMetadata\n mov x16, x0\n ldr x8, [sp, #80]\n"
            "ldp x6, x7, [sp, #64]\n ldp x4, x5, [sp, #48]\n ldp x2, x3, [sp, #32]\n ldp x0, x1, [sp, #16]\n ldp x29, x30, [sp], #96\n br x16\n");
}
