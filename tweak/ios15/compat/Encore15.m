// Encore15.m: iOS 15.6.1 缺失的常用 iOS 16 UIKit/Foundation 运行时方法安全补丁。
// 所有方法均通过 class_addMethod 注册，绝不覆盖系统原生实现。
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#include <objc/message.h>
#include <objc/runtime.h>

static void encore15_add_instance(Class cls, SEL sel, id block, const char *types) {
    if (!cls || class_getInstanceMethod(cls, sel)) return;
    class_addMethod(cls, sel, imp_implementationWithBlock(block), types);
}

static void encore15_add_class(Class cls, SEL sel, id block, const char *types) {
    if (!cls) return;
    Class meta = object_getClass((id)cls);
    if (!meta || class_getInstanceMethod(meta, sel)) return;
    class_addMethod(meta, sel, imp_implementationWithBlock(block), types);
}

__attribute__((constructor))
static void encore15_install_runtime_shims(void) {
    if (NSProcessInfo.processInfo.operatingSystemVersion.majorVersion != 15) return;

    // iOS 16+: -[UIViewController setNeedsUpdateOfSupportedInterfaceOrientations]
    // 降级触发 iOS 15 旋转刷新，避免强调用崩溃（ChatGPT/Gemini/微信常用）。
    encore15_add_instance(
        [UIViewController class],
        sel_registerName("setNeedsUpdateOfSupportedInterfaceOrientations"),
        ^(id self) {
            [UIViewController attemptRotationToDeviceOrientation];
        },
        "v@:"
    );

    // iOS 16+: +[UISheetPresentationControllerDetent customDetentWithIdentifier:resolver:]
    // iOS 15 仅支持 medium/large，遇到自定义高度 sheet 时安全退化为 mediumDetent。
    Class detentCls = objc_getClass("UISheetPresentationControllerDetent");
    encore15_add_class(
        detentCls,
        sel_registerName("customDetentWithIdentifier:resolver:"),
        ^id(id self, NSString *identifier, id resolver) {
            SEL med = sel_registerName("mediumDetent");
            if ([self respondsToSelector:med]) {
                return ((id (*)(id, SEL))objc_msgSend)(self, med);
            }
            return nil;
        },
        "@@:@@"
    );

    // iOS 16+: -[UISheetPresentationController invalidateDetents]
    Class sheetCls = objc_getClass("UISheetPresentationController");
    encore15_add_instance(
        sheetCls,
        sel_registerName("invalidateDetents"),
        ^(id self) {
            // iOS 15 无动态自定义 detent 重算，安全空操作
        },
        "v@:"
    );

    // iOS 16+: -[UIWindowScene requestGeometryUpdateWithPreferences:errorHandler:]
    Class sceneCls = objc_getClass("UIWindowScene");
    encore15_add_instance(
        sceneCls,
        sel_registerName("requestGeometryUpdateWithPreferences:errorHandler:"),
        ^(id self, id preferences, void (^errorHandler)(NSError *)) {
            [UIViewController attemptRotationToDeviceOrientation];
        },
        "v@:@@?"
    );

    // iOS 16+: -[UIPasteControl ...] 与 -[UICalendarView ...] 等无需强崩时由 MissingClasses 兜底。
    // iOS 16+: -[UITextView isFindInteractionEnabled] / setFindInteractionEnabled:
    encore15_add_instance(
        [UITextView class],
        sel_registerName("isFindInteractionEnabled"),
        ^BOOL(id self) { return NO; },
        "B@:"
    );
    encore15_add_instance(
        [UITextView class],
        sel_registerName("setFindInteractionEnabled:"),
        ^(id self, BOOL enabled) {},
        "v@:B"
    );

    // iOS 16+: -[WKWebView isFindInteractionEnabled] / setFindInteractionEnabled:
    Class wkCls = objc_getClass("WKWebView");
    encore15_add_instance(
        wkCls,
        sel_registerName("isFindInteractionEnabled"),
        ^BOOL(id self) { return NO; },
        "B@:"
    );
    encore15_add_instance(
        wkCls,
        sel_registerName("setFindInteractionEnabled:"),
        ^(id self, BOOL enabled) {},
        "v@:B"
    );

    // iOS 16+: -[UINavigationItem style] / setStyle:
    encore15_add_instance(
        [UINavigationItem class],
        sel_registerName("style"),
        ^NSInteger(id self) { return 0; },
        "q@:"
    );
    encore15_add_instance(
        [UINavigationItem class],
        sel_registerName("setStyle:"),
        ^(id self, NSInteger style) {},
        "v@:q"
    );
}
