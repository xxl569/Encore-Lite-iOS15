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

// ObservationRegistrar / LazyState 可选弱桩（iOS 15 精简路径安全空操作）
__attribute__((weak, visibility("hidden"))) void encore_observation_changed(void) {}
__attribute__((weak, visibility("hidden"))) void encore_quote_changed(void) {}
__attribute__((weak, visibility("hidden"))) void encore_row_actions_changed(bool show) { (void)show; }
__attribute__((weak, visibility("hidden"))) uint64_t encoreViewReader(void) { return 0; }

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

static void encore15_add_assoc_object(Class cls, const char *getterName, const char *setterName, id (^defaultVal)(void)) {
    if (!cls) return;
    SEL gSel = sel_registerName(getterName);
    SEL sSel = sel_registerName(setterName);
    const void *key = (const void *)gSel;
    encore15_add_instance(cls, gSel, ^id(id self) {
        id val = objc_getAssociatedObject(self, key);
        if (val) return val;
        return defaultVal ? defaultVal() : nil;
    }, "@@:");
    encore15_add_instance(cls, sSel, ^(id self, id val) {
        objc_setAssociatedObject(self, key, val, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }, "v@:@");
}

static void encore15_add_assoc_int(Class cls, const char *getterName, const char *setterName, NSInteger defaultVal) {
    if (!cls) return;
    SEL gSel = sel_registerName(getterName);
    SEL sSel = sel_registerName(setterName);
    const void *key = (const void *)gSel;
    encore15_add_instance(cls, gSel, ^NSInteger(id self) {
        NSNumber *n = objc_getAssociatedObject(self, key);
        return n ? n.integerValue : defaultVal;
    }, "q@:");
    encore15_add_instance(cls, sSel, ^(id self, NSInteger val) {
        objc_setAssociatedObject(self, key, @(val), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }, "v@:q");
}

static void encore15_add_assoc_bool(Class cls, const char *getterName, const char *setterName, BOOL defaultVal) {
    if (!cls) return;
    SEL gSel = sel_registerName(getterName);
    SEL sSel = sel_registerName(setterName);
    const void *key = (const void *)gSel;
    encore15_add_instance(cls, gSel, ^BOOL(id self) {
        NSNumber *n = objc_getAssociatedObject(self, key);
        return n ? n.boolValue : defaultVal;
    }, "B@:");
    encore15_add_instance(cls, sSel, ^(id self, BOOL val) {
        objc_setAssociatedObject(self, key, @(val), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }, "v@:B");
}

// iOS 16+: UIWindowSceneGeometry 轻量代理，供 -[UIWindowScene effectiveGeometry] 返回非空几何信息。
@interface EncoreWindowSceneGeometry15 : NSObject
@property (nonatomic, weak) UIWindowScene *scene;
@end

@implementation EncoreWindowSceneGeometry15
- (CGRect)systemFrame {
    UIWindowScene *sc = self.scene;
    if (sc) return sc.coordinateSpace.bounds;
    return UIScreen.mainScreen.bounds;
}
- (UIInterfaceOrientation)interfaceOrientation {
    UIWindowScene *sc = self.scene;
    return sc ? sc.interfaceOrientation : UIInterfaceOrientationPortrait;
}
- (CGSize)minimumSize { return CGSizeZero; }
- (CGSize)maximumSize { return CGSizeMake(100000.0, 100000.0); }
- (NSInteger)resizingRestrictions { return 0; }
@end

static void encore15_install_all(void) {
    // iOS 16+: -[UNUserNotificationCenter setBadgeCount:withCompletionHandler:]
    // 降级到 UIApplication.applicationIconBadgeNumber，并在主线程安全触发 completionHandler(nil) 防止 Swift async 挂起。
    Class uncCls = objc_getClass("UNUserNotificationCenter");
    encore15_add_instance(
        uncCls,
        sel_registerName("setBadgeCount:withCompletionHandler:"),
        ^(id self, NSInteger newBadgeCount, void (^completionHandler)(NSError *error)) {
            void (^apply)(void) = ^{
                UIApplication *app = [UIApplication sharedApplication];
                if (app) app.applicationIconBadgeNumber = newBadgeCount;
                if (completionHandler) completionHandler(nil);
            };
            if ([NSThread isMainThread]) {
                apply();
            } else {
                dispatch_async(dispatch_get_main_queue(), apply);
            }
        },
        "v@:q@?"
    );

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

    // iOS 16+: -[UIWindowScene requestGeometryUpdateWithPreferences:errorHandler:] & effectiveGeometry
    Class sceneCls = objc_getClass("UIWindowScene");
    encore15_add_instance(
        sceneCls,
        sel_registerName("requestGeometryUpdateWithPreferences:errorHandler:"),
        ^(id self, id preferences, void (^errorHandler)(NSError *)) {
            [UIViewController attemptRotationToDeviceOrientation];
        },
        "v@:@@?"
    );
    encore15_add_instance(
        sceneCls,
        sel_registerName("effectiveGeometry"),
        ^id(id self) {
            EncoreWindowSceneGeometry15 *geo = [EncoreWindowSceneGeometry15 new];
            geo.scene = (UIWindowScene *)self;
            return geo;
        },
        "@@:"
    );

    // iOS 16+: UIImage 可变值 SF Symbols 与 UIImageSymbolConfiguration 单色配置
    encore15_add_class(
        [UIImage class],
        sel_registerName("systemImageNamed:variableValue:withConfiguration:"),
        ^id(id self, NSString *name, double value, UIImageConfiguration *configuration) {
            (void)value;
            return [UIImage systemImageNamed:name withConfiguration:configuration];
        },
        "@@:@d@"
    );
    encore15_add_class(
        [UIImage class],
        sel_registerName("imageNamed:inBundle:variableValue:withConfiguration:"),
        ^id(id self, NSString *name, NSBundle *bundle, double value, UIImageConfiguration *configuration) {
            (void)value;
            return [UIImage imageNamed:name inBundle:bundle withConfiguration:configuration];
        },
        "@@:@@d@"
    );
    encore15_add_class(
        [UIImageSymbolConfiguration class],
        sel_registerName("configurationPreferringMonochrome"),
        ^id(id self) {
            return [UIImageSymbolConfiguration unspecifiedConfiguration];
        },
        "@@:"
    );

    // iOS 16+: NSURL path(percentEncoded:) 与 appending(path:/component:directoryHint:)
    encore15_add_instance(
        [NSURL class],
        sel_registerName("URLByAppendingPathComponent:directoryHint:"),
        ^id(NSURL *self, NSString *component, NSInteger hint) {
            if (!component) return self;
            if (hint == 1) return [self URLByAppendingPathComponent:component isDirectory:YES];
            if (hint == 2) return [self URLByAppendingPathComponent:component isDirectory:NO];
            return [self URLByAppendingPathComponent:component];
        },
        "@@:@q"
    );
    encore15_add_instance(
        [NSURL class],
        sel_registerName("URLByAppendingPath:directoryHint:"),
        ^id(NSURL *self, NSString *path, NSInteger hint) {
            if (!path) return self;
            if (hint == 1) return [self URLByAppendingPathComponent:path isDirectory:YES];
            if (hint == 2) return [self URLByAppendingPathComponent:path isDirectory:NO];
            return [self URLByAppendingPathComponent:path];
        },
        "@@:@q"
    );
    encore15_add_instance(
        [NSURL class],
        sel_registerName("pathWithPercentEncoded:"),
        ^id(NSURL *self, BOOL percentEncoded) {
            if (percentEncoded) {
                NSURLComponents *comps = [NSURLComponents componentsWithURL:self resolvingAgainstBaseURL:YES];
                if (comps.percentEncodedPath) return comps.percentEncodedPath;
            }
            return self.path ?: @"";
        },
        "@@:B"
    );

    // iOS 16+: -[UITextView isFindInteractionEnabled] / setFindInteractionEnabled:
    encore15_add_assoc_bool([UITextView class], "isFindInteractionEnabled", "setFindInteractionEnabled:", NO);

    // iOS 16+: -[WKWebView isFindInteractionEnabled] / setFindInteractionEnabled: & isInspectable (16.4)
    Class wkCls = objc_getClass("WKWebView");
    encore15_add_assoc_bool(wkCls, "isFindInteractionEnabled", "setFindInteractionEnabled:", NO);
    encore15_add_assoc_bool(wkCls, "isInspectable", "setInspectable:", NO);

    // iOS 16+: UINavigationItem 分组按钮与风格属性（数组属性默认返回 @[] 避免 Swift 桥接解包崩溃）
    Class navItemCls = [UINavigationItem class];
    encore15_add_assoc_int(navItemCls, "style", "setStyle:", 0);
    encore15_add_assoc_object(navItemCls, "leadingItemGroups", "setLeadingItemGroups:", ^id { return @[]; });
    encore15_add_assoc_object(navItemCls, "centerItemGroups", "setCenterItemGroups:", ^id { return @[]; });
    encore15_add_assoc_object(navItemCls, "trailingItemGroups", "setTrailingItemGroups:", ^id { return @[]; });
    encore15_add_assoc_object(navItemCls, "pinnedTrailingGroup", "setPinnedTrailingGroup:", nil);
    encore15_add_assoc_object(navItemCls, "customizationIdentifier", "setCustomizationIdentifier:", nil);
    encore15_add_assoc_object(navItemCls, "titleMenuProvider", "setTitleMenuProvider:", nil);
    encore15_add_assoc_object(navItemCls, "documentProperties", "setDocumentProperties:", nil);
    encore15_add_assoc_object(navItemCls, "renameDelegate", "setRenameDelegate:", nil);

    // iOS 16+: UIBarButtonItem / UIButton / UIContextMenuConfiguration / UICollectionView / UITableView / UIPageControl
    encore15_add_assoc_bool([UIBarButtonItem class], "isHidden", "setHidden:", NO);
    encore15_add_assoc_int([UIBarButtonItem class], "preferredMenuElementOrder", "setPreferredMenuElementOrder:", 0);
    encore15_add_assoc_int([UIButton class], "preferredMenuElementOrder", "setPreferredMenuElementOrder:", 0);
    Class ctxMenuCls = objc_getClass("UIContextMenuConfiguration");
    encore15_add_assoc_int(ctxMenuCls, "preferredMenuElementOrder", "setPreferredMenuElementOrder:", 0);
    encore15_add_assoc_int(ctxMenuCls, "badgeCount", "setBadgeCount:", 0);
    encore15_add_assoc_int([UICollectionView class], "selfSizingInvalidation", "setSelfSizingInvalidation:", 1);
    encore15_add_assoc_int([UITableView class], "selfSizingInvalidation", "setSelfSizingInvalidation:", 1);
    encore15_add_assoc_int([UIPageControl class], "direction", "setDirection:", 0);
}

__attribute__((constructor))
static void encore15_install_runtime_shims(void) {
    if (NSProcessInfo.processInfo.operatingSystemVersion.majorVersion != 15) return;
    encore15_install_all();
    // 兜底延迟加载的框架（如 UserNotifications / WebKit）
    dispatch_async(dispatch_get_main_queue(), ^{
        encore15_install_all();
    });
}
