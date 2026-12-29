// UISearchTab, on top of our UITab (shims/missing/uikit/UIKitClasses.m). For iOS 16 it is in shims/missing/swiftui/UIKitGaps.m.
#import <Foundation/Foundation.h>
#import <objc/message.h>

__attribute__((visibility("default")))
@interface UITab : NSObject
- (instancetype)initWithTitle:(NSString *)title image:(id)image identifier:(NSString *)identifier viewControllerProvider:(id)provider;
@end

__attribute__((visibility("default")))
@interface UISearchTab : UITab
@property (nonatomic) BOOL automaticallyActivatesSearch;
- (instancetype)initWithViewControllerProvider:(id)provider;
@end

@implementation UISearchTab
- (instancetype)initWithViewControllerProvider:(id)provider {
    Class images = objc_getClass("UIImage"), view = objc_getClass("UIView");
    id image = ((id (*)(Class, SEL, id))objc_msgSend)(images, sel_registerName("systemImageNamed:"), @"magnifyingglass");
    NSString *title = [[NSBundle bundleForClass:view] localizedStringForKey:@"Search" value:@"Search" table:nil];
    return [super initWithTitle:title image:image identifier:@"Tab.Search" viewControllerProvider:provider];
}
// A search tab always has this title and picture.
- (instancetype)initWithTitle:(NSString *)title image:(id)image identifier:(NSString *)identifier viewControllerProvider:(id)provider {
    return [self initWithViewControllerProvider:provider];
}
@end
