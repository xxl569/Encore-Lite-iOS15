#pragma once
// Which half of Encore Lite a phone uses. The hooks, encore-patch and the control app are built once and are the same everywhere: what differs
// between iOS 16 and 17 is in ios16/system.h and ios17/system.h, and each has its own libraries. Nobody who uses it has to know.
#include <stdbool.h>
#include <stddef.h>
#include <stdlib.h>
#import <Foundation/Foundation.h>

typedef struct {
    int major, newestMinor;                 // up to which there are libraries; -1: for all
    bool byMinor;                           // the libraries and lists are in a folder for each minor version: .../17.3
    const char *const *provided; size_t providedCount;      // the libraries that take the place of the system's, by install name
    const char *runtimeHooks;               // empty: leave them
    bool fromOriginals;                     // updating a patch starts again from the App Store's files
    bool uikit;                             // EncoreUIKit16 is for it
    bool packs;                             // its library has the runtime functions that know parameter packs: exported apps call them there
    bool arriveLate;                        // an app's files can follow long after its folder, of which launchd says nothing
} ELSystem;

#include "ios15/system.h"
#include "ios16/system.h"
#include "ios17/system.h"

// NULL: an iOS that Encore Lite does not know, where nothing may be touched.
static inline const ELSystem *ELSystemFor(NSOperatingSystemVersion v) {
    const ELSystem *all[] = {&kSystem15, &kSystem16, &kSystem17};
    for (size_t i = 0; i < sizeof all / sizeof *all; i++)
        if (all[i]->major == v.majorVersion && (all[i]->newestMinor < 0 || v.minorVersion <= all[i]->newestMinor)) return all[i];
    return NULL;
}
static inline const ELSystem *ELSystemHere(void) {
#if TARGET_OS_OSX                           // the tests on a Mac
    const char *asked = getenv("ENCORE_SYSTEM");
    if (asked && !strncmp(asked, "15", 2)) return &kSystem15;
    return asked && !strncmp(asked, "17", 2) ? &kSystem17 : &kSystem16;
#else
    static const ELSystem *here; static dispatch_once_t once;
    dispatch_once(&once, ^{ here = ELSystemFor(NSProcessInfo.processInfo.operatingSystemVersion); });
    return here;
#endif
}
// "iOS 16", for messages.
static inline NSString *ELSystemName(void) {
    const ELSystem *here = ELSystemHere();
    return [NSString stringWithFormat:@"iOS %ld", here ? (long)here->major : (long)NSProcessInfo.processInfo.operatingSystemVersion.majorVersion];
}
