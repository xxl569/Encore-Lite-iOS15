#pragma once
#import <Foundation/Foundation.h>

static NSString *text(id value) { return [value isKindOfClass:NSString.class] ? value : @""; }
static NSDictionary *dictionary(id value) { return [value isKindOfClass:NSDictionary.class] ? value : @{}; }
static NSArray *list(id value) { return [value isKindOfClass:NSArray.class] ? value : @[]; }
static id entry(NSArray *array, id index) {
    return [index isKindOfClass:NSNumber.class] && [index unsignedIntegerValue] < array.count ? array[[index unsignedIntegerValue]] : nil;
}
static NSDictionary *reportBody(NSData *report) {
    const char *end = report.length ? memchr(report.bytes, '\n', report.length) : NULL;
    if (!end) return @{};
    NSUInteger start = (NSUInteger)(end - (const char *)report.bytes) + 1;
    NSData *data = [report subdataWithRange:NSMakeRange(start, report.length - start)];
    return dictionary([NSJSONSerialization JSONObjectWithData:data options:0 error:nil]);
}

// A TCC termination can name the missing usage description only in details (issue 56).
static NSString *privacyDetail(NSDictionary *termination) {
    if (![text(termination[@"namespace"]) isEqual:@"TCC"]) return nil;
    for (id detail in list(termination[@"details"])) {
        if (text(detail).length) return detail;
    }
    return nil;
}

// Issues 29 and 46: the main thread can be healthy. Both symbols must be on the faulting thread.
static BOOL cellularFailure(NSDictionary *body) {
    NSDictionary *exception = dictionary(body[@"exception"]);
    if (![text(exception[@"type"]) isEqual:@"EXC_BAD_ACCESS"] ||
        ![entry(list(exception[@"rawCodes"]), @1) isEqual:@0]) return NO;
    NSArray *frames = list(dictionary(entry(list(body[@"threads"]), body[@"faultingThread"]))[@"frames"]);
    NSString *first = text(dictionary(frames.firstObject)[@"symbol"]);
    if (![first isEqual:@"_platform_strlen"] && ![first isEqual:@"strlen"]) return NO;
    for (id frame in frames) {
        if ([text(dictionary(frame)[@"symbol"]) isEqual:@"-[NEPathEventObserver handleEvent:forPID:UUID:]"]) return YES;
    }
    return NO;
}
