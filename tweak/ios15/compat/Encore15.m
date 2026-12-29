// Encore15.m: iOS 15.6.1 缺失的常用 iOS 16 UIKit/Foundation 运行时方法安全补丁。
// 所有方法均通过 class_addMethod 注册，绝不覆盖系统原生实现。
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#include <objc/message.h>
#include <objc/runtime.h>
#include <pthread/qos.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

// iOS 16+ HealthKit 新增跑步与潜水指标标识符常量（避免高版本 App 强链接崩溃）
__attribute__((visibility("default"), used)) NSString *const HKQuantityTypeIdentifierRunningGroundContactTime = @"HKQuantityTypeIdentifierRunningGroundContactTime";
__attribute__((visibility("default"), used)) NSString *const HKQuantityTypeIdentifierRunningPower = @"HKQuantityTypeIdentifierRunningPower";
__attribute__((visibility("default"), used)) NSString *const HKQuantityTypeIdentifierRunningSpeed = @"HKQuantityTypeIdentifierRunningSpeed";
__attribute__((visibility("default"), used)) NSString *const HKQuantityTypeIdentifierRunningStrideLength = @"HKQuantityTypeIdentifierRunningStrideLength";
__attribute__((visibility("default"), used)) NSString *const HKQuantityTypeIdentifierRunningVerticalOscillation = @"HKQuantityTypeIdentifierRunningVerticalOscillation";
__attribute__((visibility("default"), used)) NSString *const HKQuantityTypeIdentifierUnderwaterDepth = @"HKQuantityTypeIdentifierUnderwaterDepth";
__attribute__((visibility("default"), used)) NSString *const HKQuantityTypeIdentifierWaterTemperature = @"HKQuantityTypeIdentifierWaterTemperature";

// iOS 16+ libswift_Concurrency.dylib 新增的 swift_task_currentPriority 在 iOS 15.6.1 缺失。
// Darwin qos_class_t 枚举值与 Swift JobPriority / TaskPriority 数值一致（0x21/0x19/0x15/0x11/0x09）。
__attribute__((visibility("default"), used))
size_t swift_task_currentPriority(const void *task) {
    (void)task;
    qos_class_t q = qos_class_self();
    return q ? (size_t)q : (size_t)QOS_CLASS_DEFAULT;
}

// ObservationRegistrar 可选变更通知弱桩（iOS 15 精简路径安全空操作）
__attribute__((weak, visibility("hidden"))) void encore_observation_changed(void) {}
__attribute__((weak, visibility("hidden"))) void encore_quote_changed(void) {}
__attribute__((weak, visibility("hidden"))) void encore_row_actions_changed(bool show) { (void)show; }

// swift-perception 的 iOS 17 可用性检查转发，避免混入 iOS 27 Section 依赖
typedef struct { uint32_t platform, version; } encore15_build_version;
extern bool _availability_version_check(uint32_t count, encore15_build_version versions[]);
__attribute__((visibility("default"), used))
bool encore_observation_check(uint32_t count, encore15_build_version versions[]) {
    static uint32_t minOS = 0;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSString *s = NSBundle.mainBundle.infoDictionary[@"MinimumOSVersion"];
        NSArray<NSString *> *parts = [s isKindOfClass:NSString.class] ? [s componentsSeparatedByString:@"."] : nil;
        uint32_t maj = parts.count > 0 ? (uint32_t)parts[0].intValue : 0;
        uint32_t mn = parts.count > 1 ? (uint32_t)parts[1].intValue : 0;
        minOS = (maj << 16) | ((mn & 0xff) << 8);
    });
    for (uint32_t i = 0; i < count; i++) {
        if (versions[i].platform == 2 && (versions[i].version >> 16) == 17 && versions[i].version <= minOS) return true;
    }
    return _availability_version_check(count, versions);
}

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
