#pragma once
#include <stdint.h>
#include <string.h>

// Match LC_BUILD_VERSION (0xMMMMmmpp). Missing components are zero.
// Zero is reserved for invalid or missing deployment targets.
static inline uint32_t encore_target_version(const char *version) {
    if (!version || !*version) return 0;
    uint32_t value = 0;
    for (int part = 0; ; ++part) {
        if (part >= 3 || *version < '0' || *version > '9') return 0;
        unsigned n = 0;
        const char *start = version;
        do {
            if (version - start >= (part ? 3 : 5)) return 0;
            n = n * 10 + (*version++ - '0');
            if (n > (part ? 255 : 65535)) return 0;
        } while (*version >= '0' && *version <= '9');
        if (!part && !n) return 0;
        value |= (uint32_t)n << (16 - 8 * part);
        if (!*version) return value;
        if (*version++ != '.') return 0;
    }
}

#ifdef __OBJC__
#import <Foundation/Foundation.h>

static inline uint32_t ELVersionNumber(NSString *version) {
    if (![version isKindOfClass:NSString.class]) return 0;
    const char *s = version.UTF8String;
    return s && strlen(s) == version.length ? encore_target_version(s) : 0;
}

static inline uint32_t ELHostVersion(void) {
    NSOperatingSystemVersion v = NSProcessInfo.processInfo.operatingSystemVersion;
    return (uint32_t)(v.majorVersion << 16 | v.minorVersion << 8 | v.patchVersion);
}

static inline BOOL ELMeetsMinimum(NSString *system, NSString *minimum) {
    uint32_t required = ELVersionNumber(minimum);
    return required && ELVersionNumber(system) >= required;
}
#endif
