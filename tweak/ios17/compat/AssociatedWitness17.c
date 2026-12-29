// shims/mobile/AssociatedWitness.c, and one more answer that iOS 17 needs.
//
// iOS 17 has the protocol CameraCaptureIntent, and iOS 18 gave it the associated type AppContext. The descriptor of that requirement is
// NULL here, so whoever asks for the type (our CameraCaptureIntent.appContext does, and Halide calls it as it opens) would make the runtime
// index the witness table with (0 - requirement base). The app's conformance names the type all the same: in its list of witnesses for
// requirements, where the runtime skips those it does not know.
#include <stddef.h>
#include <stdint.h>

static const void *typeInConformance(void *table, const void *type);
#define ENCORE_TYPE_IN_CONFORMANCE typeInConformance
#include "../../../shims/mobile/AssociatedWitness.c"

static const void *unsigned_(const void *pointer) { return (const void *)((uintptr_t)pointer & 0x7fffffffff); }     // of the system's types: signed

static const void *relative(const int32_t *field) {     // may go through a pointer (low bit); the next bit is for the caller
    if (!*field) return NULL;
    const uintptr_t to = (uintptr_t)field + (intptr_t)(*field & ~3);
    return *field & 1 ? *(const void *const *)to : (const void *)to;
}

// swift/ABI/Metadata.h, TargetProtocolConformanceDescriptor
static const void *typeInConformance(void *table, const void *type) {
    const int32_t *conformance = table ? unsigned_(*(const void **)table) : NULL;
    if (!conformance || !type) return NULL;
    const uint32_t flags = (uint32_t)conformance[3];
    if (!(flags & 1u << 16) || flags >> 24) return NULL;             // no such list; packs, which come before it
    const int32_t *at = conformance + 4;
    if (flags & 1u << 6) at++;                                       // the module of a retroactive conformance
    at += 3 * (flags >> 8 & 0xff);                                   // the requirements of a conditional one
    const char *name = NULL;
    for (uint32_t i = 0, count = (uint32_t)*at++; i < count; i++, at += 2) {
        const char *found = (const char *)(at + 1) + (at[1] & ~1);
        if (!(at[1] & 1) || relative(at) || *found == '\xff') continue;      // a function; a requirement that this iOS has; a conformance
        if (name) return NULL;                                       // two that it does not have: which one is not known
        name = found;
    }
    if (!name) return NULL;
    size_t length = 0;
    while (name[length]) { const unsigned char c = (unsigned char)name[length]; length += c >= 0x18 && c < 0x20 ? 9 : c < 0x18 ? 5 : 1; }
    const uintptr_t kind = *(const uintptr_t *)type;
    if (kind != 0x200 && kind != 0x201) return NULL;                 // a struct or an enum: descriptor, then the generic arguments
    const void *context = unsigned_(((const void *const *)type)[1]);
    MangledNameFn demangle = (MangledNameFn)dlsym(swiftCore(), "swift_getTypeByMangledNameInContext");
    return demangle ? demangle(name, length, context, (const void *const *)type + 2) : NULL;
}
