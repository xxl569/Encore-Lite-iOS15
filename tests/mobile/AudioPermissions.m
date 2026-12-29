// clang -fobjc-arc -framework Foundation tests/mobile/AudioPermissions.m -o /tmp/audio && /tmp/audio
#import <Foundation/Foundation.h>
#import <objc/runtime.h>

// Only Foundation is linked. No permission prompt or audio hardware is involved.
@interface TestAudioApplication : NSObject @end
@implementation TestAudioApplication @end
@interface TestSynthesizer : NSObject @end
@implementation TestSynthesizer @end
@interface TestAudioApplication (Permissions)
- (NSInteger)microphoneInjectionPermission;
+ (void)requestMicrophoneInjectionPermissionWithCompletionHandler:(void (^)(NSInteger))done;
@end
@interface TestSynthesizer (Permissions)
+ (NSUInteger)personalVoiceAuthorizationStatus;
+ (void)requestPersonalVoiceAuthorizationWithCompletionHandler:(void (^)(NSUInteger))done;
@end

// Keep the constructor from installing process-wide forwarding in the test.
@interface EncoreAppZeroResponder : NSObject @end
@implementation EncoreAppZeroResponder @end
static Class testClass(const char *name) {
    if (!strcmp(name, "AVAudioApplication")) return TestAudioApplication.class;
    if (!strcmp(name, "AVSpeechSynthesizer")) return TestSynthesizer.class;
    return objc_getClass(name);
}
#define objc_getClass testClass
#import "../../shims/mobile/AppSelectorGaps.m"
#undef objc_getClass
#import "../../shims/missing/uikit/AudioPermissions.h"

@interface Session : NSObject
@property int requests;
@end
@implementation Session
- (void)requestRecordPermission:(void (^)(BOOL))done { self.requests++; done(YES); }
@end

int main(void) {
    @autoreleasepool {
        installAudioPermissions();
        __weak NSObject *weak;
        @autoreleasepool {
            NSObject *token = [NSObject new];
            weak = token;
            add("AVSpeechSynthesizer", "personalVoiceAuthorizationStatus", ^NSUInteger(id self) { return token.hash; }, "Q@:", YES);
        }
        assert(!weak);
        installAudioPermissions();
        assert([[TestAudioApplication new] microphoneInjectionPermission] == 'srds');
        assert([TestSynthesizer personalVoiceAuthorizationStatus] == 2);
        __block int injection = 0, voice = 0, denied = 0, allowed = 0;
        [TestAudioApplication requestMicrophoneInjectionPermissionWithCompletionHandler:^(NSInteger status) {
            assert(status == 'srds'); injection++;
        }];
        [TestSynthesizer requestPersonalVoiceAuthorizationWithCompletionHandler:^(NSUInteger status) {
            assert(status == 2); voice++;
        }];
        [TestAudioApplication requestMicrophoneInjectionPermissionWithCompletionHandler:nil];
        [TestSynthesizer requestPersonalVoiceAuthorizationWithCompletionHandler:nil];

        Session *session = [Session new];
        void (^reject)(BOOL) = ^(BOOL granted) { assert(!granted); denied++; };
        for (id value in @[@"", @" \n\t", @1, NSNull.null]) requestRecording(session, value, reject);
        requestRecording(session, nil, reject);
        requestRecording(nil, @"Record", reject);
        requestRecording([NSObject new], @"Record", reject);
        requestRecording(session, @"Record", nil);
        assert(!session.requests && !denied && !voice && !injection);
        requestRecording(session, @"录音", ^(BOOL granted) { assert(granted); allowed++; });
        assert(session.requests == 1 && allowed == 1);
        dispatch_async(dispatch_get_main_queue(), ^{
            assert(denied == 7 && voice == 1 && injection == 1);
            puts("Audio permission tests passed");
            exit(0);
        });
    }
    dispatch_main();
}
