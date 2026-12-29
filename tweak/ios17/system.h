#pragma once
// iOS 17.0 to 17.3: a library for each of them, because each has some of what the one before lacks, and a type that is there twice breaks apps.
// Observation and Synchronization's neighbours are the system's own. The first is called as the shims look for it.
static const char *const kProvided17[] = {
    "/usr/lib/EncoreApps16.dylib", "/usr/lib/swift/libswift_errno.dylib", "/usr/lib/swift/libswift_stdio.dylib", "/usr/lib/swift/libswift_signal.dylib",
};
static const ELSystem kSystem17 = {
    .major = 17, .newestMinor = 3, .byMinor = true,
    .provided = kProvided17, .providedCount = sizeof kProvided17 / sizeof *kProvided17,
    // The section iOS 17's Swift reads an app's own conformance lookups from (newerHooks in ../patcher/rewrite.cpp).
    .runtimeHooks = "__swift59_hooks",
    // A patched app no longer says what the names were that nothing had, so what the library of a new version has for them would not be found.
    .fromOriginals = true, .uikit = false, .packs = false, .arriveLate = true,
};
