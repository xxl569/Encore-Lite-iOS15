// Apple's own apps are not supported (issue 39): nothing here installs or changes them.
#pragma once
#import <Foundation/Foundation.h>

static inline BOOL ELAppleIdentifier(id value) {
    return [value isKindOfClass:NSString.class] && [value length] > 10 &&
           [value rangeOfString:@"com.apple." options:NSAnchoredSearch | NSCaseInsensitiveSearch].location == 0;
}
