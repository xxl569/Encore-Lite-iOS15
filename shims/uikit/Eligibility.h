#pragma once
#include <stdbool.h>
#include <string.h>
#include <strings.h>

#include "../common/ApplicationPath.h"
#include "../common/SystemVersion.h"

static bool encore_app_identifier(const char *identifier, const char *type) {
    if (!identifier || !*identifier || *identifier == '.' || strstr(identifier, "..")) return false;
    for (const char *p = identifier; *p; ++p) {
        if (*p == '.' && !p[1]) return false;
        if (!strchr("0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ.-", *p)) return false;
    }
    return type && !strcmp(type, "APPL") && strncasecmp(identifier, "com.apple.", 10);
}

static inline bool encore_eligible(uint32_t host, const char *identifier, const char *type, const char *minimum) {
    uint32_t major = host >> 16;
    return (major == 15 || major == 16) && encore_app_identifier(identifier, type) && encore_target_version(minimum) > host;
}
