// iOS 16 terminates the process if the legacy EventKit request has no matching
// usage description. The new FullAccess and WriteOnly keys do not satisfy TCC.
#pragma once
#import <Foundation/Foundation.h>
#import <objc/message.h>

static void installEventKit(id (^usage)(NSString *)) {
    const char *names[] = {"requestFullAccessToEventsWithCompletion:", "requestWriteOnlyAccessToEventsWithCompletion:",
                           "requestFullAccessToRemindersWithCompletion:"};
    for (int i = 0; i < 3; i++) {
        NSUInteger type = i == 2 ? 1 : 0;       // EKEntityTypeEvent, EKEntityTypeReminder
        add("EKEventStore", names[i], ^(id store, void (^done)(BOOL, NSError *)) {
            if (!done) return;
            // iOS 16 has no access for writing only. With the older description the user is asked for the calendar as a whole, and decides;
            // refusing by itself would take "add to calendar" away from apps that support iOS 16's way.
            id purpose = usage(type ? @"NSRemindersUsageDescription" : @"NSCalendarsUsageDescription");
            if (![purpose isKindOfClass:NSString.class] ||
                ![purpose stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].length) {
                dispatch_async(dispatch_get_main_queue(), ^{ done(NO, nil); });
                return;
            }
            ((void (*)(id, SEL, NSUInteger, id))objc_msgSend)(store, sel_registerName("requestAccessToEntityType:completion:"),
                                                              type, done);
        }, "v@:@?", NO);
    }
}
