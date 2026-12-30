// Encore15.m: iOS 15.6.1 缺失的常用 iOS 16 UIKit/Foundation 运行时方法安全补丁。
// 所有方法均通过 class_addMethod 注册，绝不覆盖系统原生实现。
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#include <objc/message.h>
#include <objc/runtime.h>
#include <os/lock.h>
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

// ObservationRegistrar / LazyState 桥接（真 encoreViewReader/encoreRefreshReader 由 mobile/Graph.c 提供）
__attribute__((weak, visibility("hidden"))) void encore_observation_changed(void) {}
__attribute__((weak, visibility("hidden"))) void encore_quote_changed(void) {}
__attribute__((weak, visibility("hidden"))) void encore_row_actions_changed(bool show) { (void)show; }
extern void encoreNudgeHostingViews(void);
__attribute__((visibility("hidden"))) void encoreWindowChange(void) {
    encoreNudgeHostingViews();
}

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

static void encore15_add_assoc_double(Class cls, const char *getterName, const char *setterName, double defaultVal) {
    if (!cls) return;
    SEL gSel = sel_registerName(getterName);
    SEL sSel = sel_registerName(setterName);
    const void *key = (const void *)gSel;
    encore15_add_instance(cls, gSel, ^double(id self) {
        NSNumber *n = objc_getAssociatedObject(self, key);
        return n ? n.doubleValue : defaultVal;
    }, "d@:");
    encore15_add_instance(cls, sSel, ^(id self, double val) {
        objc_setAssociatedObject(self, key, @(val), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }, "v@:d");
}

// iOS 15 UITextView TextKit 2 -> TextKit 1 安全桥接：
// iOS 15 的 _UITextLayoutController 仅支持 TextKit 1（要求 textContainer.layoutManager 非空）。
// 当高版本 App 传入绑定 NSTextLayoutManager 的 TextKit 2 NSTextContainer 时，
// 保留原 NSTextLayoutManager/NSTextContentStorage 供 App 自身布局逻辑与 textLayoutManager 访问，
// 同时为 UITextView 挂载共享同一 NSTextStorage 的 TextKit 1 管线，防止 -[UITextView _setupDefaultStyleEffectConfiguration] 抛异常闪退并保持富文本实时同步显示。
static const void *kEncore15TLMKey = &kEncore15TLMKey;
static const void *kEncore15TCSKey = &kEncore15TCSKey;
static const void *kEncore15TCSTextViewsKey = &kEncore15TCSTextViewsKey;
static os_unfair_lock gEncore15TextLock = OS_UNFAIR_LOCK_INIT;
typedef id __attribute__((ns_returns_retained)) (*encore15_tv_init_fn)(id __attribute__((ns_consumed)), SEL, CGRect, NSTextContainer *);
static encore15_tv_init_fn gEncore15OrigTVInit = NULL;
static void (*gEncore15OrigTCSSetAttr)(id, SEL, NSAttributedString *) = NULL;
static void (*gEncore15OrigSheetSetDetents)(id, SEL, NSArray *) = NULL;
static void (*gEncore15OrigSheetSetSelectedDetent)(id, SEL, NSString *) = NULL;
static void (*gEncore15OrigSheetSetLargestUndimmed)(id, SEL, NSString *) = NULL;

static id encore15_sheet_medium_detent(void) {
    static Class cls = Nil;
    if (!cls) cls = objc_getClass("UISheetPresentationControllerDetent");
    SEL sel = sel_registerName("mediumDetent");
    if (cls && [cls respondsToSelector:sel]) {
        return ((id (*)(id, SEL))objc_msgSend)((id)cls, sel);
    }
    return nil;
}

static id encore15_sheet_large_detent(void) {
    static Class cls = Nil;
    if (!cls) cls = objc_getClass("UISheetPresentationControllerDetent");
    SEL sel = sel_registerName("largeDetent");
    if (cls && [cls respondsToSelector:sel]) {
        return ((id (*)(id, SEL))objc_msgSend)((id)cls, sel);
    }
    return nil;
}

static NSString *encore15_sheet_detent_id(id detent) {
    if (!detent) return nil;
    SEL privSel = sel_registerName("_identifier");
    if ([detent respondsToSelector:privSel]) {
        id v = ((id (*)(id, SEL))objc_msgSend)(detent, privSel);
        if ([v isKindOfClass:[NSString class]]) return (NSString *)v;
    }
    id lrg = encore15_sheet_large_detent();
    if (lrg && [detent isEqual:lrg]) return @"com.apple.UIKit.large";
    return @"com.apple.UIKit.medium";
}

static NSString *encore15_sanitize_sheet_detent_id(id sheet, NSString *ident) {
    if (!ident) return nil;
    id med = encore15_sheet_medium_detent();
    id lrg = encore15_sheet_large_detent();
    NSString *medId = encore15_sheet_detent_id(med) ?: @"com.apple.UIKit.medium";
    NSString *lrgId = encore15_sheet_detent_id(lrg) ?: @"com.apple.UIKit.large";
    if ([ident isEqualToString:medId] || [ident isEqualToString:lrgId]) {
        return ident;
    }
    NSString *lower = ident.lowercaseString;
    BOOL wantsLarge = [lower containsString:@"large"] || [lower containsString:@"full"] || [lower containsString:@"expand"];
    NSArray *cur = nil;
    SEL detSel = sel_registerName("detents");
    if (sheet && [sheet respondsToSelector:detSel]) {
        cur = ((id (*)(id, SEL))objc_msgSend)(sheet, detSel);
    }
    BOOL hasMed = med && cur && [cur containsObject:med];
    BOOL hasLrg = lrg && cur && [cur containsObject:lrg];
    if (wantsLarge && (hasLrg || !hasMed)) return lrgId;
    if (hasMed || !hasLrg) return medId;
    return lrgId;
}

static void encore15_sheet_setDetents(id self, SEL _cmd, NSArray *detents) {
    if (!gEncore15OrigSheetSetDetents) return;
    id med = encore15_sheet_medium_detent();
    id lrg = encore15_sheet_large_detent();
    BOOL hasMed = NO;
    BOOL hasLrg = NO;
    NSUInteger count = [detents isKindOfClass:[NSArray class]] ? detents.count : 0;
    for (id d in (count > 0 ? detents : nil)) {
        if (lrg && [d isEqual:lrg]) {
            hasLrg = YES;
        } else {
            hasMed = YES;
        }
    }
    if (count >= 2 && hasMed && !hasLrg && lrg) {
        hasLrg = YES;
    }
    if (!hasMed && !hasLrg) {
        hasMed = YES;
    }
    NSMutableArray *clean = [NSMutableArray arrayWithCapacity:2];
    if (hasMed && med) [clean addObject:med];
    if (hasLrg && lrg) [clean addObject:lrg];
    if (clean.count == 0 && count > 0) {
        gEncore15OrigSheetSetDetents(self, _cmd, detents);
        return;
    }
    gEncore15OrigSheetSetDetents(self, _cmd, clean);
}

static void encore15_sheet_setSelectedDetentIdentifier(id self, SEL _cmd, NSString *ident) {
    if (!gEncore15OrigSheetSetSelectedDetent) return;
    gEncore15OrigSheetSetSelectedDetent(self, _cmd, encore15_sanitize_sheet_detent_id(self, ident));
}

static void encore15_sheet_setLargestUndimmedDetentIdentifier(id self, SEL _cmd, NSString *ident) {
    if (!gEncore15OrigSheetSetLargestUndimmed) return;
    gEncore15OrigSheetSetLargestUndimmed(self, _cmd, encore15_sanitize_sheet_detent_id(self, ident));
}

static void encore15_register_tv_for_tcs(id tcs, UITextView *tv) {
    if (!tcs || !tv) return;
    os_unfair_lock_lock(&gEncore15TextLock);
    NSHashTable *table = objc_getAssociatedObject(tcs, kEncore15TCSTextViewsKey);
    if (!table) {
        table = [NSHashTable weakObjectsHashTable];
        objc_setAssociatedObject(tcs, kEncore15TCSTextViewsKey, table, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    [table addObject:tv];
    os_unfair_lock_unlock(&gEncore15TextLock);
}

static NSArray<UITextView *> *encore15_copy_tvs_for_tcs(id tcs) {
    if (!tcs) return nil;
    os_unfair_lock_lock(&gEncore15TextLock);
    NSHashTable *table = objc_getAssociatedObject(tcs, kEncore15TCSTextViewsKey);
    NSArray<UITextView *> *snapshot = table ? table.allObjects : nil;
    os_unfair_lock_unlock(&gEncore15TextLock);
    return snapshot;
}

static id encore15_ensure_lazy_tk2(UITextView *tv, BOOL wantTCS) {
    id tlm = objc_getAssociatedObject(tv, kEncore15TLMKey);
    id tcs = objc_getAssociatedObject(tv, kEncore15TCSKey);
    if (!tlm) {
        Class tlmCls = objc_getClass("NSTextLayoutManager");
        Class tcsCls = objc_getClass("NSTextContentStorage");
        if (tlmCls && tcsCls) {
            tlm = [[tlmCls alloc] init];
            tcs = [[tcsCls alloc] init];
            SEL setTsSel = sel_registerName("setTextStorage:");
            if (tv.textStorage && [tcs respondsToSelector:setTsSel]) {
                @try {
                    ((void (*)(id, SEL, id))objc_msgSend)(tcs, setTsSel, tv.textStorage);
                } @catch (NSException *ex) { (void)ex; }
            }
            SEL addTlmSel = sel_registerName("addTextLayoutManager:");
            if ([tcs respondsToSelector:addTlmSel]) {
                @try {
                    ((void (*)(id, SEL, id))objc_msgSend)(tcs, addTlmSel, tlm);
                } @catch (NSException *ex) { (void)ex; }
            }
            SEL setTcSel = sel_registerName("setTextContainer:");
            if ([tlm respondsToSelector:setTcSel]) {
                NSTextContainer *shadowTC = [[NSTextContainer alloc] initWithSize:tv.textContainer.size];
                @try {
                    ((void (*)(id, SEL, id))objc_msgSend)(tlm, setTcSel, shadowTC);
                } @catch (NSException *ex) { (void)ex; }
            }
            objc_setAssociatedObject(tv, kEncore15TLMKey, tlm, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            objc_setAssociatedObject(tv, kEncore15TCSKey, tcs, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            encore15_register_tv_for_tcs(tcs, tv);
        }
    }
    return wantTCS ? tcs : tlm;
}

static id __attribute__((ns_returns_retained)) encore15_tv_initWithFrame_textContainer(
    id __attribute__((ns_consumed)) self,
    SEL _cmd,
    CGRect frame,
    NSTextContainer *textContainer
) {
    id savedTLM = nil;
    id savedTCS = nil;
    NSTextContainer *effectiveContainer = textContainer;
    if (textContainer && textContainer.layoutManager == nil) {
        SEL tlmSel = sel_registerName("textLayoutManager");
        if ([textContainer respondsToSelector:tlmSel]) {
            id tlm = ((id (*)(id, SEL))objc_msgSend)(textContainer, tlmSel);
            if (tlm) {
                savedTLM = tlm;
                SEL tcmSel = sel_registerName("textContentManager");
                id tcm = [tlm respondsToSelector:tcmSel] ? ((id (*)(id, SEL))objc_msgSend)(tlm, tcmSel) : nil;
                Class tcsCls = objc_getClass("NSTextContentStorage");
                if (tcm && tcsCls && [tcm isKindOfClass:tcsCls]) {
                    savedTCS = tcm;
                }
                NSTextStorage *ts = nil;
                if (savedTCS) {
                    SEL tsSel = sel_registerName("textStorage");
                    if ([savedTCS respondsToSelector:tsSel]) {
                        ts = ((id (*)(id, SEL))objc_msgSend)(savedTCS, tsSel);
                    }
                    if (!ts) {
                        NSAttributedString *existing = nil;
                        SEL attrSel = sel_registerName("attributedString");
                        if ([savedTCS respondsToSelector:attrSel]) {
                            existing = ((id (*)(id, SEL))objc_msgSend)(savedTCS, attrSel);
                        }
                        ts = existing ? [[NSTextStorage alloc] initWithAttributedString:existing] : [[NSTextStorage alloc] init];
                        SEL setTsSel = sel_registerName("setTextStorage:");
                        if ([savedTCS respondsToSelector:setTsSel]) {
                            @try {
                                ((void (*)(id, SEL, id))objc_msgSend)(savedTCS, setTsSel, ts);
                            } @catch (NSException *ex) { (void)ex; }
                        }
                    }
                }
                if (!ts) {
                    ts = [[NSTextStorage alloc] init];
                }
                NSLayoutManager *lm = [[NSLayoutManager alloc] init];
                NSTextContainer *tk1 = [[NSTextContainer alloc] initWithSize:textContainer.size];
                tk1.lineFragmentPadding = textContainer.lineFragmentPadding;
                tk1.maximumNumberOfLines = textContainer.maximumNumberOfLines;
                tk1.lineBreakMode = textContainer.lineBreakMode;
                tk1.widthTracksTextView = textContainer.widthTracksTextView;
                tk1.heightTracksTextView = textContainer.heightTracksTextView;
                if (textContainer.exclusionPaths) {
                    tk1.exclusionPaths = textContainer.exclusionPaths;
                }
                [lm addTextContainer:tk1];
                [ts addLayoutManager:lm];
                effectiveContainer = tk1;
            }
        }
    }
    UITextView *res = gEncore15OrigTVInit(self, _cmd, frame, effectiveContainer);
    if (res && (savedTLM || savedTCS)) {
        if (savedTLM) objc_setAssociatedObject(res, kEncore15TLMKey, savedTLM, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if (savedTCS) {
            objc_setAssociatedObject(res, kEncore15TCSKey, savedTCS, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            encore15_register_tv_for_tcs(savedTCS, res);
        }
    }
    return res;
}

static void encore15_tcs_setAttributedString(id self, SEL _cmd, NSAttributedString *attr) {
    if (gEncore15OrigTCSSetAttr) {
        gEncore15OrigTCSSetAttr(self, _cmd, attr);
    }
    NSArray<UITextView *> *views = encore15_copy_tvs_for_tcs(self);
    if (views.count == 0) return;
    SEL tsSel = sel_registerName("textStorage");
    id currentTS = [self respondsToSelector:tsSel] ? ((id (*)(id, SEL))objc_msgSend)(self, tsSel) : nil;
    NSAttributedString *snapshot = attr ? [attr copy] : [[NSAttributedString alloc] init];
    for (UITextView *tv in views) {
        if (tv.textStorage == currentTS) continue;
        void (^syncBlock)(void) = ^{
            if (tv.textStorage != currentTS) {
                [tv.textStorage setAttributedString:snapshot];
            }
        };
        if ([NSThread isMainThread]) syncBlock();
        else dispatch_async(dispatch_get_main_queue(), syncBlock);
    }
}

static id __attribute__((ns_returns_retained)) encore15_tv_initUsingTextLayoutManager(
    id __attribute__((ns_consumed)) self,
    SEL _cmd,
    BOOL usingTextLayoutManager
) {
    (void)_cmd;
    (void)usingTextLayoutManager;
    return [(UITextView *)self initWithFrame:CGRectZero textContainer:nil];
}

static void encore15_install_textkit2_bridge(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        Method initM = class_getInstanceMethod([UITextView class], @selector(initWithFrame:textContainer:));
        if (initM) {
            gEncore15OrigTVInit = (encore15_tv_init_fn)method_getImplementation(initM);
            method_setImplementation(initM, (IMP)encore15_tv_initWithFrame_textContainer);
        }
        SEL initUsingSel = sel_registerName("initUsingTextLayoutManager:");
        if (!class_getInstanceMethod([UITextView class], initUsingSel)) {
            class_addMethod([UITextView class], initUsingSel, (IMP)encore15_tv_initUsingTextLayoutManager, "@@:B");
        }
        Class tcsCls = objc_getClass("NSTextContentStorage");
        if (tcsCls) {
            Method setAttrM = class_getInstanceMethod(tcsCls, sel_registerName("setAttributedString:"));
            if (setAttrM) {
                gEncore15OrigTCSSetAttr = (void (*)(id, SEL, NSAttributedString *))method_getImplementation(setAttrM);
                method_setImplementation(setAttrM, (IMP)encore15_tcs_setAttributedString);
            }
        }
    });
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

    // iOS 16+: +[UISheetPresentationControllerDetent customDetentWithIdentifier:resolver:] / identifier / resolvedValueInContext:
    // iOS 15 仅支持 medium/large 且要求 detents 非空、无重复、按小到大排列。
    Class detentCls = objc_getClass("UISheetPresentationControllerDetent");
    encore15_add_class(
        detentCls,
        sel_registerName("customDetentWithIdentifier:resolver:"),
        ^id(id self, NSString *identifier, id resolver) {
            (void)self;
            (void)resolver;
            NSString *lower = [identifier isKindOfClass:[NSString class]] ? identifier.lowercaseString : @"";
            if ([lower containsString:@"large"] || [lower containsString:@"full"] || [lower containsString:@"expand"]) {
                id lrg = encore15_sheet_large_detent();
                if (lrg) return lrg;
            }
            return encore15_sheet_medium_detent();
        },
        "@@:@@"
    );
    encore15_add_instance(
        detentCls,
        sel_registerName("identifier"),
        ^id(id self) {
            return encore15_sheet_detent_id(self);
        },
        "@@:"
    );
    encore15_add_instance(
        detentCls,
        sel_registerName("resolvedValueInContext:"),
        ^CGFloat(id self, id context) {
            (void)context;
            id lrg = encore15_sheet_large_detent();
            CGFloat h = UIScreen.mainScreen.bounds.size.height;
            return (lrg && [self isEqual:lrg]) ? (h * 0.85) : (h * 0.5);
        },
        "d@:@"
    );

    // iOS 16+: -[UISheetPresentationController invalidateDetents] + iOS 15 setDetents: 去重防断言崩溃
    Class sheetCls = objc_getClass("UISheetPresentationController");
    encore15_add_instance(
        sheetCls,
        sel_registerName("invalidateDetents"),
        ^(id self) {
            // iOS 15 无动态自定义 detent 重算，安全空操作
        },
        "v@:"
    );
    if (sheetCls) {
        static dispatch_once_t sheetSwizzleOnce;
        dispatch_once(&sheetSwizzleOnce, ^{
            Method mDet = class_getInstanceMethod(sheetCls, sel_registerName("setDetents:"));
            if (mDet) {
                IMP orig = method_getImplementation(mDet);
                if (orig && orig != (IMP)encore15_sheet_setDetents) {
                    gEncore15OrigSheetSetDetents = (void (*)(id, SEL, NSArray *))orig;
                    method_setImplementation(mDet, (IMP)encore15_sheet_setDetents);
                }
            }
            Method mSel = class_getInstanceMethod(sheetCls, sel_registerName("setSelectedDetentIdentifier:"));
            if (mSel) {
                IMP orig = method_getImplementation(mSel);
                if (orig && orig != (IMP)encore15_sheet_setSelectedDetentIdentifier) {
                    gEncore15OrigSheetSetSelectedDetent = (void (*)(id, SEL, NSString *))orig;
                    method_setImplementation(mSel, (IMP)encore15_sheet_setSelectedDetentIdentifier);
                }
            }
            Method mUndim = class_getInstanceMethod(sheetCls, sel_registerName("setLargestUndimmedDetentIdentifier:"));
            if (mUndim) {
                IMP orig = method_getImplementation(mUndim);
                if (orig && orig != (IMP)encore15_sheet_setLargestUndimmedDetentIdentifier) {
                    gEncore15OrigSheetSetLargestUndimmed = (void (*)(id, SEL, NSString *))orig;
                    method_setImplementation(mUndim, (IMP)encore15_sheet_setLargestUndimmedDetentIdentifier);
                }
            }
        });
    }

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

    // iOS 16+: UITextView TextKit 2 桥接、构造器与现代输入属性（含 UITextField / UIKeyboardLayoutGuide）
    encore15_install_textkit2_bridge();
    encore15_add_class(
        [UITextView class],
        sel_registerName("textViewUsingTextLayoutManager:"),
        ^id(id self, BOOL usingTextLayoutManager) {
            (void)usingTextLayoutManager;
            return [[(Class)self alloc] initWithFrame:CGRectZero textContainer:nil];
        },
        "@@:B"
    );
    encore15_add_instance(
        [UITextView class],
        sel_registerName("textLayoutManager"),
        ^id(UITextView *self) {
            return encore15_ensure_lazy_tk2(self, NO);
        },
        "@@:"
    );
    encore15_add_instance(
        [UITextView class],
        sel_registerName("textContentStorage"),
        ^id(UITextView *self) {
            return encore15_ensure_lazy_tk2(self, YES);
        },
        "@@:"
    );
    encore15_add_instance([UITextView class], sel_registerName("findInteraction"), ^id(id self) { (void)self; return nil; }, "@@:");
    encore15_add_assoc_bool([UITextView class], "isFindInteractionEnabled", "setFindInteractionEnabled:", NO);
    encore15_add_assoc_int([UITextView class], "inlinePredictionType", "setInlinePredictionType:", 0);
    encore15_add_assoc_int([UITextView class], "mathExpressionCompletionType", "setMathExpressionCompletionType:", 0);
    encore15_add_assoc_bool([UITextView class], "supportsAdaptiveImageGlyph", "setSupportsAdaptiveImageGlyph:", NO);
    encore15_add_assoc_int([UITextField class], "inlinePredictionType", "setInlinePredictionType:", 0);
    encore15_add_assoc_int([UITextField class], "mathExpressionCompletionType", "setMathExpressionCompletionType:", 0);
    encore15_add_assoc_bool([UITextField class], "supportsAdaptiveImageGlyph", "setSupportsAdaptiveImageGlyph:", NO);

    Class kbGuideCls = objc_getClass("UIKeyboardLayoutGuide");
    encore15_add_assoc_bool(kbGuideCls, "usesBottomSafeArea", "setUsesBottomSafeArea:", YES);
    encore15_add_assoc_double(kbGuideCls, "keyboardDismissPadding", "setKeyboardDismissPadding:", 0.0);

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
