// Build for Catalyst with ARC and UIKit. Only test doubles receive the fallback methods.
#import <UIKit/UIKit.h>
#import <objc/message.h>
#import <objc/runtime.h>

@interface TestImage : NSObject
@property (nonatomic, strong) id image;
@end
@implementation TestImage @end
@interface TestButton : TestImage @end
@implementation TestButton
- (void)setSymbolImage:(id)image withContentTransition:(id)transition { self.image = @"native"; }
@end
@interface TestChecker : NSObject @end
@implementation TestChecker @end
static Class lookup(const char *name) {
    if (!strcmp(name, "UIImageView")) return TestImage.class;
    if (!strcmp(name, "UIBarButtonItem")) return TestButton.class;
    if (!strcmp(name, "UIApplication")) return TestChecker.class;
    if (!strcmp(name, "UITextChecker")) return TestChecker.class;
    return Nil;
}
#define objc_getClass lookup
#import "../../shims/mobile/UIKitSelectors.m"
#undef objc_getClass

int main(void) {
    @autoreleasepool {
        assert(!class_getInstanceMethod(TestChecker.class, sel_registerName("activateSceneSessionForRequest:errorHandler:")));
        TestImage *view = [TestImage new];
        TestButton *button = [TestButton new];
        id image = [NSObject new], effect = [NSObject new], transition = [NSObject new];
        __block int calls = 0;
        void (^done)(id) = ^(id context) {
            assert([context valueForKey:@"sender"] == view);
            assert(![[context valueForKey:@"isFinished"] boolValue]);
            assert([context valueForKey:@"effect"] == effect && ![context valueForKey:@"contentTransition"]);
            calls++;
        };
        for (NSString *name in @[@"addSymbolEffect:options:animated:completion:", @"removeSymbolEffectOfType:options:animated:completion:"]) {
            void (*send)(id, SEL, id, id, BOOL, id) = (void *)objc_msgSend;
            send(view, NSSelectorFromString(name), effect, nil, YES, done);
            send(view, NSSelectorFromString(name), effect, nil, NO, nil);
        }
        ((void (*)(id, SEL, id, id, id, id))objc_msgSend)(view,
            sel_registerName("setSymbolImage:withContentTransition:options:completion:"), image, transition, nil, ^(id context) {
                assert([context valueForKey:@"contentTransition"] == transition && ![context valueForKey:@"effect"]);
                calls++;
            });
        assert(view.image == image);
        ((void (*)(id, SEL, id, id))objc_msgSend)(button, sel_registerName("setSymbolImage:withContentTransition:"), image, transition);
        assert([button.image isEqual:@"native"]);
        ((void (*)(id, SEL, id, id, id))objc_msgSend)(button, sel_registerName("setSymbolImage:withContentTransition:options:"), image, transition, nil);
        assert(button.image == image);
        ((void (*)(id, SEL, id, NSRange, BOOL, id))objc_msgSend)([TestChecker new],
            sel_registerName("requestGrammarCheckingOfString:range:waitForAllResults:completionHandler:"),
            @"word", NSMakeRange(0, 4), YES, ^(NSArray *results) {
                assert(results && !results.count);
                calls++;
            });
        assert(calls == 0);
        dispatch_async(dispatch_get_main_queue(), ^{
            assert(calls == 4);
            puts("UIKit selector completion tests passed");
            exit(0);
        });
    }
    dispatch_main();
}
