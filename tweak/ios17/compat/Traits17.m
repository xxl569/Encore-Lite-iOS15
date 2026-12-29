// UITraitListEnvironment, the one trait class iOS 18 added. An app that registers for changes of every trait passes it too, and iOS 17 ends an app
// whose trait has no name (Chrome). Here it is a trait like an app's own: nothing sets it, so everybody reads the default, "unspecified".
#import <UIKit/UIKit.h>

__attribute__((visibility("default"), objc_runtime_name("UITraitListEnvironment")))
@interface EncoreListEnvironmentTrait : NSObject <UINSIntegerTraitDefinition>
@end
@implementation EncoreListEnvironmentTrait
+ (NSInteger)defaultValue { return 0; }
+ (NSString *)name { return @"ListEnvironment"; }
+ (NSString *)identifier { return @"UITraitListEnvironment"; }
@end
