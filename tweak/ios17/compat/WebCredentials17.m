// ASAuthorizationWebBrowserPublicKeyCredentialManager (iOS 17.4), for browsers that offer the phone's passkeys: here always refused.
#import <Foundation/Foundation.h>

enum { Denied = 1 };
__attribute__((objc_runtime_name("ASAuthorizationWebBrowserPublicKeyCredentialManager"))) @interface EncoreWebCredentials : NSObject
@end
@implementation EncoreWebCredentials
+ (BOOL)isDeviceConfiguredForPasskeys { return NO; }
- (NSInteger)authorizationStateForPlatformCredentials { return Denied; }
- (void)requestAuthorizationForPublicKeyCredentials:(void (^)(NSInteger))done { dispatch_async(dispatch_get_main_queue(), ^{ done(Denied); }); }
- (void)platformCredentialsForRelyingParty:(NSString *)party completionHandler:(void (^)(NSArray *))done { dispatch_async(dispatch_get_main_queue(), ^{ done(@[]); }); }
@end

// ScrollTargetBehavior._updateEnvironment(_:context:), what SwiftUI does for a behaviour that has none of its own: nothing.
__attribute__((visibility("default"))) void encore_update_environment(void)
    __asm__("_$s7SwiftUI20ScrollTargetBehaviorPAAE18_updateEnvironment_7contextyAA0G6ValuesVz_AA01_cdeG7ContextVtF");
void encore_update_environment(void) {}
