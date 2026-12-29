// clang -fobjc-arc -Wall -Werror -framework Foundation tweak/tests/CrashDetails.m -o /tmp/details && /tmp/details
#import <Foundation/Foundation.h>
#include <assert.h>
#import "../app/CrashDetails.h"

int main(void) {
    @autoreleasepool {
        NSString *key = @"NSCalendarsUsageDescription";
        assert([privacyDetail(@{@"namespace":@"TCC", @"details":@[NSNull.null, key]}) isEqual:key]);
        assert(!privacyDetail(@{@"namespace":@"DYLD", @"details":@[key]}));
        assert(!privacyDetail(@{@"namespace":@"TCC", @"details":key}));
        NSDictionary *top = @{@"symbol":@"_platform_strlen"};
        NSDictionary *path = @{@"symbol":@"-[NEPathEventObserver handleEvent:forPID:UUID:]"};
        NSMutableDictionary *body = [@{@"exception":@{@"type":@"EXC_BAD_ACCESS", @"rawCodes":@[@1,@0]},
            @"threads":@[@{@"frames":@[top]}, @{@"frames":@[top, @{}, path]}],
            @"faultingThread":@1} mutableCopy];
        NSData *json = [NSJSONSerialization dataWithJSONObject:body options:0 error:nil];
        NSMutableData *report = [NSMutableData dataWithBytes:"{}\n" length:3];
        [report appendData:json];
        assert(cellularFailure(reportBody(report)));
        assert(!cellularFailure(reportBody(json)));
        for (id index in @[@0, @9, NSNull.null, @"1"]) {
            body[@"faultingThread"] = index;
            assert(!cellularFailure(body));
        }
        body[@"faultingThread"] = @1;
        body[@"exception"] = @{@"type":@"EXC_BAD_ACCESS", @"rawCodes":@[@1,@4]};
        assert(!cellularFailure(body));
        puts("Crash details passed");
    }
}
