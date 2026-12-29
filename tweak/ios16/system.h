#pragma once
// iOS 16: one library for all of it, and stand-ins for the frameworks and Swift libraries that came with iOS 17.
static const char *const kProvided16[] = {
    "/usr/lib/EncoreApps16.dylib", "/usr/lib/swift/libswiftObservation.dylib", "/usr/lib/swift/libswiftSynchronization.dylib",
    "/usr/lib/swift/libswift_errno.dylib", "/usr/lib/swift/libswift_stdio.dylib", "/usr/lib/swift/libswift_signal.dylib",
    "/System/Library/Frameworks/ImagePlayground.framework/ImagePlayground",
    "/System/Library/Frameworks/ContactProvider.framework/ContactProvider",
};
static const ELSystem kSystem16 = {
    .major = 16, .newestMinor = -1, .byMinor = false,
    .provided = kProvided16, .providedCount = sizeof kProvided16 / sizeof *kProvided16,
    .runtimeHooks = "", .fromOriginals = false, .uikit = true, .packs = true, .arriveLate = false,
};
