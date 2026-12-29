#import <Foundation/Foundation.h>
#import <objc/message.h>

// Asking iOS 16 without a microphone purpose string terminates the process.
static void requestRecording(id session, id purpose, void (^done)(BOOL)) {
    if (!done) return;
    SEL request = sel_registerName("requestRecordPermission:");
    if (![purpose isKindOfClass:NSString.class] ||
        ![purpose stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].length ||
        ![session respondsToSelector:request]) {
        dispatch_async(dispatch_get_main_queue(), ^{ done(NO); });
        return;
    }
    ((void (*)(id, SEL, void (^)(BOOL)))objc_msgSend)(session, request, done);
}
