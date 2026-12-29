#pragma once
// iOS 15: 专属兼容库与伴随运行库集合（面向 iPhone 8 Plus / iOS 15.6.1 等 iOS 15 设备）
static const char *const kProvided15[] = {
    "/usr/lib/EncoreApps16.dylib",
    "/usr/lib/swift/libswiftObservation.dylib",
    "/usr/lib/swift/libswiftSynchronization.dylib",
    "/usr/lib/swift/libswift_errno.dylib",
    "/usr/lib/swift/libswift_stdio.dylib",
    "/usr/lib/swift/libswift_signal.dylib",
    "/System/Library/Frameworks/ImagePlayground.framework/ImagePlayground",
    "/System/Library/Frameworks/ContactProvider.framework/ContactProvider",
};
static const ELSystem kSystem15 = {
    .major = 15, .newestMinor = -1, .byMinor = false,
    .provided = kProvided15, .providedCount = sizeof kProvided15 / sizeof *kProvided15,
    .runtimeHooks = "", .fromOriginals = false, .uikit = true, .packs = true, .arriveLate = false,
};
