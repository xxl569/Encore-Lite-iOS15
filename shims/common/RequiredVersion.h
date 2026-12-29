// The iOS an app was made for. An exported app (exportApp in tweak/patcher/main.mm) has to say that it runs on iOS 16, or nothing installs it; what
// it said before is under a name of ours.
#pragma once
#import <Foundation/Foundation.h>

static inline NSString *encoreRequiredVersion(NSDictionary *info) {
    id before = info[@"EncoreMinimumOSVersion"], now = info[@"MinimumOSVersion"];
    return [before isKindOfClass:NSString.class] ? before : [now isKindOfClass:NSString.class] ? now : nil;
}
