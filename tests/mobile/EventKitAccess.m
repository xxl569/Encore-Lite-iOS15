// clang -fobjc-arc -Wall -Werror -framework Foundation tests/mobile/EventKitAccess.m -o /tmp/eventkit && /tmp/eventkit
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#include <assert.h>

@interface Store : NSObject
@property NSUInteger calls, type;
@end
@implementation Store
- (void)requestAccessToEntityType:(NSUInteger)type completion:(void (^)(BOOL, NSError *))done {
    self.calls++;
    self.type = type;
    done(YES, nil);
}
@end

static NSDictionary *info;
static void add(const char *className, const char *selector, id block, const char *types, BOOL onClass) {
    assert(!strcmp(className, "EKEventStore") && !onClass);
    BOOL added = class_addMethod(Store.class, sel_registerName(selector), imp_implementationWithBlock(block), types);
    assert(added);
}

#import "../../shims/mobile/EventKitAccess.h"

static void check(NSString *name, NSDictionary *keys, NSInteger expected) {
    info = keys;
    Store *store = [Store new];
    __block int count = 0;
    void (^done)(BOOL, NSError *) = ^(BOOL granted, NSError *error) {
        assert(granted == (expected >= 0) && !error);
        count++;
    };
    ((void (*)(id, SEL, id))objc_msgSend)(store, NSSelectorFromString(name), nil);
    assert(!store.calls);
    ((void (*)(id, SEL, id))objc_msgSend)(store, NSSelectorFromString(name), done);
    if (expected < 0) {
        assert(!store.calls && !count);
        NSDate *limit = [NSDate dateWithTimeIntervalSinceNow:1];
        while (!count && limit.timeIntervalSinceNow > 0)
            [NSRunLoop.mainRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.01]];
    } else {
        assert(store.calls == 1 && store.type == (NSUInteger)expected);
    }
    assert(count == 1);
}

int main(void) {
    @autoreleasepool {
        installEventKit(^id(NSString *key) { return info[key]; });
        NSString *events = @"requestFullAccessToEventsWithCompletion:";
        NSString *reminders = @"requestFullAccessToRemindersWithCompletion:";
        NSString *write = @"requestWriteOnlyAccessToEventsWithCompletion:";
        NSDictionary *both = @{@"NSCalendarsUsageDescription": @"Calendar", @"NSRemindersUsageDescription": @"Reminder"};
        check(events, @{}, -1);
        check(reminders, @{@"NSRemindersFullAccessUsageDescription": @"New"}, -1);
        check(events, @{@"NSCalendarsFullAccessUsageDescription": @"New"}, -1);
        check(events, @{@"NSRemindersUsageDescription": @"Reminder"}, -1);
        check(reminders, @{@"NSCalendarsUsageDescription": @"Calendar"}, -1);
        for (id bad in @[@"", @"  \n", @42, NSNull.null])
            check(reminders, @{@"NSRemindersUsageDescription": bad}, -1);
        check(events, both, 0);
        check(reminders, both, 1);
        check(write, both, 0);
        check(write, @{@"NSCalendarsWriteOnlyAccessUsageDescription": @"New"}, -1);
        puts("EventKit access tests passed");
    }
}
