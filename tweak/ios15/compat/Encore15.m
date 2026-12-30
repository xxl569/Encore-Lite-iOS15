// Encore15.m: iOS 15.6.1 缺失的常用 iOS 16 UIKit/Foundation 运行时方法安全补丁。
// 所有方法均通过 class_addMethod 注册，绝不覆盖系统原生实现。
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#include <math.h>
#include <objc/message.h>
#include <objc/runtime.h>
#include <os/lock.h>
#include <pthread/qos.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>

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
static const void *kEncore15TLMTextViewsKey = &kEncore15TLMTextViewsKey;
static const void *kEncore15TVBaseColorKey = &kEncore15TVBaseColorKey;
static const void *kEncore15CVPendingIPsKey = &kEncore15CVPendingIPsKey;
static const void *kEncore15CVScheduledKey = &kEncore15CVScheduledKey;
static const void *kEncore15CellLastFitKey = &kEncore15CellLastFitKey;
static const void *kEncore15TVPendingRenderOpsKey = &kEncore15TVPendingRenderOpsKey;
static const void *kEncore15TVRenderScheduledKey = &kEncore15TVRenderScheduledKey;
static const void *kEncore15TVNudgeScheduledKey = &kEncore15TVNudgeScheduledKey;
static const void *kEncore15LWLastWKey = &kEncore15LWLastWKey;
static const void *kEncore15LWLastStateKey = &kEncore15LWLastStateKey;
static os_unfair_lock gEncore15TextLock = OS_UNFAIR_LOCK_INIT;
typedef id __attribute__((ns_returns_retained)) (*encore15_tv_init_fn)(id __attribute__((ns_consumed)), SEL, CGRect, NSTextContainer *);
static encore15_tv_init_fn gEncore15OrigTVInit = NULL;
static void (*gEncore15OrigTVSetAttr)(id, SEL, NSAttributedString *) = NULL;
static void (*gEncore15OrigTCSSetAttr)(id, SEL, NSAttributedString *) = NULL;
static void (*gEncore15OrigTCSSetTextStorage)(id, SEL, id) = NULL;
static void (*gEncore15OrigTCSPerformEdit)(id, SEL, void (^)(void)) = NULL;
static void (*gEncore15OrigTLMAddRenderAttr)(id, SEL, id, id, id) = NULL;
static void (*gEncore15OrigTLMRemoveRenderAttr)(id, SEL, id, id) = NULL;
static void (*gEncore15OrigTLMSetRenderAttrs)(id, SEL, id, id) = NULL;
static void (*gEncore15OrigTLMInvalidateRange)(id, SEL, id) = NULL;
static void (*gEncore15OrigCVReconfigure)(id, SEL, NSArray<NSIndexPath *> *) = NULL;
static void (*gEncore15OrigCellInvalidateIntrinsic)(id, SEL) = NULL;
static void (*gEncore15OrigCellLayoutSubviews)(id, SEL) = NULL;
static BOOL gEncore15InSelfSizingFlush = NO;
static void (*gEncore15OrigSheetSetDetents)(id, SEL, NSArray *) = NULL;
static void (*gEncore15OrigSheetSetSelectedDetent)(id, SEL, NSString *) = NULL;
static void (*gEncore15OrigSheetSetLargestUndimmed)(id, SEL, NSString *) = NULL;
static void (*gEncore15OrigVoiceCaptionsSetDelegate)(id, SEL, id) = NULL;
static void (*gEncore15OrigVoiceCaptionsNotify)(id, SEL) = NULL;
static void (*gEncore15OrigVoiceCaptionsHandleWord)(id, SEL, double, id) = NULL;
static UIView *(*gEncore15OrigPassthroughHitTest)(UIView *, SEL, CGPoint, UIEvent *) = NULL;
static void (*gEncore15OrigLWLayoutSubviews)(UIView *, SEL) = NULL;
static void (*gEncore15OrigLWTextStorageDidEdit)(UIView *, SEL, id) = NULL;
static void (*gEncore15OrigSPTVLayoutSubviews)(UIView *, SEL) = NULL;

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

static void encore15_register_tv_for_owner(id owner, const void *key, UITextView *tv) {
    if (!owner || !tv) return;
    os_unfair_lock_lock(&gEncore15TextLock);
    NSHashTable *table = objc_getAssociatedObject(owner, key);
    if (!table) {
        table = [NSHashTable weakObjectsHashTable];
        objc_setAssociatedObject(owner, key, table, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    [table addObject:tv];
    os_unfair_lock_unlock(&gEncore15TextLock);
}

static NSArray<UITextView *> *encore15_copy_tvs_for_owner(id owner, const void *key) {
    if (!owner) return nil;
    os_unfair_lock_lock(&gEncore15TextLock);
    NSHashTable *table = objc_getAssociatedObject(owner, key);
    NSArray<UITextView *> *snapshot = table ? table.allObjects : nil;
    os_unfair_lock_unlock(&gEncore15TextLock);
    return snapshot;
}

static void encore15_register_tv_for_tcs(id tcs, UITextView *tv) {
    encore15_register_tv_for_owner(tcs, kEncore15TCSTextViewsKey, tv);
}

static void encore15_register_tv_for_tlm(id tlm, UITextView *tv) {
    encore15_register_tv_for_owner(tlm, kEncore15TLMTextViewsKey, tv);
}

static UIView *encore15_find_hosting_view(UIView *view, int depth) {
    if (!view || depth > 5) return nil;
    const char *cname = object_getClassName(view);
    if (cname && strstr(cname, "HostingView")) return view;
    for (UIView *sub in view.subviews) {
        UIView *found = encore15_find_hosting_view(sub, depth + 1);
        if (found) return found;
    }
    return nil;
}

static CGFloat encore15_hosting_fit_height(UIView *hv, CGFloat width) {
    if (!hv || width <= 10.0) return 0;
    CGSize fit = CGSizeZero;
    UIResponder *next = hv.nextResponder;
    SEL sizeInSel = sel_registerName("sizeThatFitsInSize:");
    if (next && [next isKindOfClass:[UIViewController class]] && [next respondsToSelector:sizeInSel]) {
        fit = ((CGSize (*)(id, SEL, CGSize))objc_msgSend)(next, sizeInSel, CGSizeMake(width, 10000.0));
    } else {
        fit = [hv sizeThatFits:CGSizeMake(width, 10000.0)];
    }
    if (!isfinite(fit.height) || fit.height <= 0 || fit.height >= 9999.0) return 0;
    return ceil(fit.height);
}

static void encore15_mark_textviews_in_subtree(UIView *view, UIView *stopAt, int depth) {
    if (!view || depth > 10) return;
    const char *cname = object_getClassName(view);
    if (cname && strstr(cname, "HostingView")) {
        for (UIView *cur = view; cur && cur != stopAt; cur = cur.superview) {
            [cur invalidateIntrinsicContentSize];
            [cur setNeedsLayout];
        }
        return;
    }
    if ([view isKindOfClass:[UITextView class]]) {
        UITextView *tv = (UITextView *)view;
        if (!tv.scrollEnabled) {
            if (tv.layoutManager && tv.textContainer) {
                @try {
                    [tv.layoutManager ensureLayoutForTextContainer:tv.textContainer];
                } @catch (NSException *ex) { (void)ex; }
            }
            for (UIView *cur = tv; cur && cur != stopAt; cur = cur.superview) {
                [cur invalidateIntrinsicContentSize];
                [cur setNeedsLayout];
            }
        }
        [tv setNeedsLayout];
        return;
    }
    for (UIView *sub in view.subviews) {
        encore15_mark_textviews_in_subtree(sub, stopAt, depth + 1);
    }
}

static void encore15_schedule_cv_self_sizing(UICollectionView *cv, NSArray<NSIndexPath *> *indexPaths) {
    if (!cv || indexPaths.count == 0 || !cv.window) return;
    NSMutableSet<NSIndexPath *> *pending = objc_getAssociatedObject(cv, kEncore15CVPendingIPsKey);
    if (!pending) {
        pending = [NSMutableSet set];
        objc_setAssociatedObject(cv, kEncore15CVPendingIPsKey, pending, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    for (NSIndexPath *ip in indexPaths) {
        if ([ip isKindOfClass:[NSIndexPath class]]) {
            [pending addObject:ip];
        }
    }
    NSNumber *scheduled = objc_getAssociatedObject(cv, kEncore15CVScheduledKey);
    if (scheduled.boolValue) return;
    objc_setAssociatedObject(cv, kEncore15CVScheduledKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    __weak UICollectionView *weakCV = cv;
    dispatch_async(dispatch_get_main_queue(), ^{
        UICollectionView *strongCV = weakCV;
        if (!strongCV) return;
        objc_setAssociatedObject(strongCV, kEncore15CVScheduledKey, @NO, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        NSMutableSet<NSIndexPath *> *set = objc_getAssociatedObject(strongCV, kEncore15CVPendingIPsKey);
        if (set.count == 0 || !strongCV.window) {
            [set removeAllObjects];
            return;
        }
        NSArray<NSIndexPath *> *allIPs = set.allObjects;
        [set removeAllObjects];
        UICollectionViewLayout *layout = strongCV.collectionViewLayout;
        if (!layout) return;
        NSInteger sections = strongCV.numberOfSections;
        BOOL didInvalidate = NO;
        gEncore15InSelfSizingFlush = YES;
        @try {
            for (NSIndexPath *ip in allIPs) {
                if (ip.section < 0 || ip.section >= sections ||
                    ip.item < 0 || ip.item >= [strongCV numberOfItemsInSection:ip.section]) {
                    continue;
                }
                UICollectionViewCell *cell = [strongCV cellForItemAtIndexPath:ip];
                if (!cell) continue;
                encore15_mark_textviews_in_subtree(cell.contentView, cell, 0);
                [cell.contentView setNeedsLayout];
                [cell setNeedsLayout];
                @try {
                    UICollectionViewLayoutAttributes *origAttr = [layout layoutAttributesForItemAtIndexPath:ip];
                    if (origAttr) {
                        UICollectionViewLayoutAttributes *origCopy = [origAttr copy];
                        UICollectionViewLayoutAttributes *prefAttr = [cell preferredLayoutAttributesFittingAttributes:origCopy];
                        if (prefAttr) {
                            // 兜底 iOS 15 _UIHostingView 忽略建议宽度导致 preferredLayoutAttributesFittingAttributes 高度严重偏小（如 72pt 却实际 255pt 溢出重叠）
                            UIView *hv = encore15_find_hosting_view(cell.contentView, 0);
                            CGFloat hvFitH = 0;
                            if (hv && origAttr.size.width > 10.0) {
                                CGFloat measureW = (hv.bounds.size.width > 10.0) ? hv.bounds.size.width : origAttr.size.width;
                                hvFitH = encore15_hosting_fit_height(hv, measureW);
                                if (hvFitH > prefAttr.size.height + 4.0) {
                                    CGFloat extraV = 0;
                                    if (cell.bounds.size.height > hv.bounds.size.height && hv.bounds.size.height > 1.0) {
                                        CGFloat pad = cell.bounds.size.height - hv.bounds.size.height;
                                        if (pad > 0 && pad < 80.0) extraV = pad;
                                    }
                                    prefAttr.size = CGSizeMake(prefAttr.size.width, ceil(hvFitH + extraV));
                                }
                            }
                            BOOL should = [layout shouldInvalidateLayoutForPreferredLayoutAttributes:prefAttr
                                                                              withOriginalAttributes:origAttr];
                            if (should) {
                                UICollectionViewLayoutInvalidationContext *ctx =
                                    [layout invalidationContextForPreferredLayoutAttributes:prefAttr
                                                                     withOriginalAttributes:origAttr];
                                if (ctx) {
                                    [UIView performWithoutAnimation:^{
                                        [layout invalidateLayoutWithContext:ctx];
                                    }];
                                    didInvalidate = YES;
                                }
                            }
                        }
                    }
                } @catch (NSException *ex) { (void)ex; }
            }
            if (didInvalidate) {
                [strongCV setNeedsLayout];
            }
        } @finally {
            gEncore15InSelfSizingFlush = NO;
        }
    });
}

static void encore15_notify_tv_height_change(UITextView *tv, BOOL forceSelfSizing) {
    if (!tv || ![NSThread isMainThread] || !tv.window) return;
    if (tv.scrollEnabled) return;
    CGFloat w = tv.bounds.size.width;
    BOOL heightChanged = forceSelfSizing;
    CGFloat fitH = tv.bounds.size.height;
    if (w > 10.0) {
        if (tv.layoutManager && tv.textContainer) {
            @try {
                [tv.layoutManager ensureLayoutForTextContainer:tv.textContainer];
            } @catch (NSException *ex) { (void)ex; }
        }
        CGSize fit = [tv sizeThatFits:CGSizeMake(w, 10000.0)];
        if (isfinite(fit.height)) {
            fitH = fit.height;
            if (fabs(fitH - tv.bounds.size.height) > 2.0) {
                heightChanged = YES;
            }
        }
    }
    if (!heightChanged) return;
    [tv invalidateIntrinsicContentSize];
    [tv setNeedsLayout];
    UICollectionViewCell *cell = nil;
    UICollectionView *cv = nil;
    UIView *cur = tv.superview;
    for (int depth = 0; cur && depth < 14; depth++, cur = cur.superview) {
        if (!cell && [cur isKindOfClass:[UICollectionViewCell class]]) {
            cell = (UICollectionViewCell *)cur;
        } else if ([cur isKindOfClass:[UICollectionView class]]) {
            cv = (UICollectionView *)cur;
            break;
        }
    }
    if (cell && cv) {
        NSIndexPath *ip = [cv indexPathForCell:cell];
        if (ip) {
            encore15_schedule_cv_self_sizing(cv, @[ip]);
        }
    }
}

static void encore15_sync_tcs_to_views(id tcs, NSAttributedString *explicitAttr, const char *tag) {
    NSArray<UITextView *> *views = encore15_copy_tvs_for_owner(tcs, kEncore15TCSTextViewsKey);
    if (views.count == 0) return;
    SEL tsSel = sel_registerName("textStorage");
    id currentTS = [tcs respondsToSelector:tsSel] ? ((id (*)(id, SEL))objc_msgSend)(tcs, tsSel) : nil;
    NSAttributedString *srcAttr = explicitAttr;
    if (!srcAttr) {
        SEL attrSel = sel_registerName("attributedString");
        if ([tcs respondsToSelector:attrSel]) {
            srcAttr = ((id (*)(id, SEL))objc_msgSend)(tcs, attrSel);
        }
        if (!srcAttr && [currentTS isKindOfClass:[NSAttributedString class]]) {
            srcAttr = (NSAttributedString *)currentTS;
        }
    }
    NSAttributedString *snapshot = srcAttr ? [srcAttr copy] : nil;
    (void)tag;
    void (^applyAll)(void) = ^{
        static BOOL inSync = NO;
        if (inSync) return;
        inSync = YES;
        @try {
            for (UITextView *tv in views) {
                if (snapshot && tv.textStorage && tv.textStorage != currentTS) {
                    if (![tv.textStorage isEqualToAttributedString:snapshot]) {
                        [tv.textStorage setAttributedString:snapshot];
                    }
                }
                encore15_notify_tv_height_change(tv, NO);
            }
        } @finally {
            inSync = NO;
        }
    };
    if ([NSThread isMainThread]) applyAll();
    else dispatch_async(dispatch_get_main_queue(), applyAll);
}

static NSRange encore15_tlm_range_to_nsrange(id tlm, id textRange, NSUInteger tvLen) {
    if (!tlm || !textRange || tvLen == 0) return NSMakeRange(NSNotFound, 0);
    SEL tcmSel = sel_registerName("textContentManager");
    id tcm = [tlm respondsToSelector:tcmSel] ? ((id (*)(id, SEL))objc_msgSend)(tlm, tcmSel) : nil;
    if (!tcm) return NSMakeRange(NSNotFound, 0);
    SEL docSel = sel_registerName("documentRange");
    SEL locSel = sel_registerName("location");
    SEL endSel = sel_registerName("endLocation");
    SEL offSel = sel_registerName("offsetFromLocation:toLocation:");
    if (![tcm respondsToSelector:docSel] || ![tcm respondsToSelector:offSel] ||
        ![textRange respondsToSelector:locSel] || ![textRange respondsToSelector:endSel]) {
        return NSMakeRange(NSNotFound, 0);
    }
    id docRange = ((id (*)(id, SEL))objc_msgSend)(tcm, docSel);
    if (!docRange || ![docRange respondsToSelector:locSel]) return NSMakeRange(NSNotFound, 0);
    id docLoc = ((id (*)(id, SEL))objc_msgSend)(docRange, locSel);
    id startLoc = ((id (*)(id, SEL))objc_msgSend)(textRange, locSel);
    id endLoc = ((id (*)(id, SEL))objc_msgSend)(textRange, endSel);
    if (!docLoc || !startLoc || !endLoc) return NSMakeRange(NSNotFound, 0);
    NSInteger loc = ((NSInteger (*)(id, SEL, id, id))objc_msgSend)(tcm, offSel, docLoc, startLoc);
    NSInteger len = ((NSInteger (*)(id, SEL, id, id))objc_msgSend)(tcm, offSel, startLoc, endLoc);
    if (loc < 0 || len <= 0 || (NSUInteger)loc >= tvLen) return NSMakeRange(NSNotFound, 0);
    if ((NSUInteger)loc + (NSUInteger)len > tvLen) {
        len = (NSInteger)(tvLen - (NSUInteger)loc);
    }
    return NSMakeRange((NSUInteger)loc, (NSUInteger)len);
}

@interface Encore15PendingRenderOp : NSObject
@property (nonatomic, assign) int op;
@property (nonatomic, assign) NSRange range;
@property (nonatomic, copy) id name;
@property (nonatomic, strong) id value;
@property (nonatomic, copy) NSDictionary *attrs;
@end

@implementation Encore15PendingRenderOp
@end

static void encore15_flush_pending_ts_render_ops(UITextView *tv) {
    if (!tv) return;
    objc_setAssociatedObject(tv, kEncore15TVRenderScheduledKey, @NO, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    NSMutableArray<Encore15PendingRenderOp *> *ops = objc_getAssociatedObject(tv, kEncore15TVPendingRenderOpsKey);
    if (ops.count == 0) return;
    NSArray<Encore15PendingRenderOp *> *batch = [ops copy];
    [ops removeAllObjects];
    NSTextStorage *ts = tv.textStorage;
    NSLayoutManager *lm = tv.layoutManager;
    NSUInteger tvLen = ts ? ts.length : 0;
    if (!ts || !lm || tvLen == 0) return;
    NSUInteger minLoc = NSUIntegerMax;
    NSUInteger maxEnd = 0;
    @try {
        [ts beginEditing];
        for (Encore15PendingRenderOp *item in batch) {
            NSRange r = item.range;
            if (r.location == NSNotFound || r.location >= tvLen || r.length == 0) continue;
            if (r.location + r.length > tvLen) {
                r.length = tvLen - r.location;
            }
            if (r.length == 0) continue;
            if (r.location < minLoc) minLoc = r.location;
            if (r.location + r.length > maxEnd) maxEnd = r.location + r.length;
            if (item.op == 1 && item.name) {
                if ([item.name isEqualToString:NSForegroundColorAttributeName] && [item.value isKindOfClass:[UIColor class]]) {
                    CGFloat a = 0;
                    if (![(UIColor *)item.value getRed:NULL green:NULL blue:NULL alpha:&a]) {
                        [(UIColor *)item.value getWhite:NULL alpha:&a];
                    }
                    if (a >= 0.85) {
                        objc_setAssociatedObject(tv, kEncore15TVBaseColorKey, item.value, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                    }
                }
                if (item.value) {
                    [ts addAttribute:item.name value:item.value range:r];
                } else {
                    [ts removeAttribute:item.name range:r];
                }
            } else if (item.op == 2 && item.name) {
                if ([item.name isEqualToString:NSForegroundColorAttributeName]) {
                    UIColor *baseColor = objc_getAssociatedObject(tv, kEncore15TVBaseColorKey);
                    if (!baseColor) baseColor = tv.textColor ?: [UIColor labelColor];
                    [ts addAttribute:NSForegroundColorAttributeName value:baseColor range:r];
                } else {
                    [ts removeAttribute:item.name range:r];
                }
            } else if (item.op == 3 && item.attrs.count > 0) {
                [ts addAttributes:item.attrs range:r];
            }
        }
        [ts endEditing];
        if (minLoc < maxEnd && maxEnd <= tvLen) {
            [lm invalidateDisplayForCharacterRange:NSMakeRange(minLoc, maxEnd - minLoc)];
        }
    } @catch (NSException *ex) { (void)ex; }
}

static void encore15_apply_tlm_render_op(id tlm, int op, id name, id value, id attrs, id textRange, const char *tag) {
    static BOOL inRenderSync = NO;
    if (inRenderSync) return;
    NSArray<UITextView *> *views = encore15_copy_tvs_for_owner(tlm, kEncore15TLMTextViewsKey);
    if (views.count == 0) return;
    // 在调用线程先把 TextKit 2 NSTextRange 转成字符偏移，避免异步后 textRange 失效
    NSUInteger maxLen = 0;
    for (UITextView *tv in views) {
        NSUInteger l = tv.textStorage ? tv.textStorage.length : tv.attributedText.length;
        if (l > maxLen) maxLen = l;
    }
    NSRange rawRange = encore15_tlm_range_to_nsrange(tlm, textRange, maxLen);
    if (rawRange.location == NSNotFound || rawRange.length == 0) return;
    id nameCopy = [name copy];
    id valKeep = value;
    NSDictionary *attrsCopy = [attrs isKindOfClass:[NSDictionary class]] ? [attrs copy] : nil;
    SEL addTmpSel = sel_registerName("addTemporaryAttribute:value:forCharacterRange:");
    SEL rmTmpSel = sel_registerName("removeTemporaryAttribute:forCharacterRange:");
    SEL setTmpSel = sel_registerName("setTemporaryAttributes:forCharacterRange:");
    BOOL hasTemp = views.firstObject.layoutManager &&
                   [views.firstObject.layoutManager respondsToSelector:addTmpSel] &&
                   [views.firstObject.layoutManager respondsToSelector:rmTmpSel];
    (void)tag;
    if (hasTemp && [NSThread isMainThread]) {
        inRenderSync = YES;
        @try {
            for (UITextView *tv in views) {
                NSLayoutManager *lm = tv.layoutManager;
                NSUInteger tvLen = tv.textStorage ? tv.textStorage.length : 0;
                if (!lm || tvLen == 0 || rawRange.location >= tvLen) continue;
                NSRange r = rawRange;
                if (r.location + r.length > tvLen) r.length = tvLen - r.location;
                if (r.length == 0) continue;
                @try {
                    if (op == 1 && nameCopy) {
                        if (valKeep) {
                            ((void (*)(id, SEL, id, id, NSRange))objc_msgSend)(lm, addTmpSel, nameCopy, valKeep, r);
                        } else {
                            ((void (*)(id, SEL, id, NSRange))objc_msgSend)(lm, rmTmpSel, nameCopy, r);
                        }
                    } else if (op == 2 && nameCopy) {
                        ((void (*)(id, SEL, id, NSRange))objc_msgSend)(lm, rmTmpSel, nameCopy, r);
                    } else if (op == 3 && [lm respondsToSelector:setTmpSel]) {
                        ((void (*)(id, SEL, id, NSRange))objc_msgSend)(lm, setTmpSel, (attrsCopy ?: @{}), r);
                    }
                    [lm invalidateDisplayForCharacterRange:r];
                } @catch (NSException *ex) { (void)ex; }
            }
        } @finally {
            inRenderSync = NO;
        }
        return;
    }
    // 回退路径：按 UITextView 合并同一主队列帧内全部淡入属性更新，单次 beginEditing/endEditing 批量提交，避免 60Hz 拆碎重排与整树重绘
    void (^enqueue)(void) = ^{
        for (UITextView *tv in views) {
            NSLayoutManager *lm = tv.layoutManager;
            if (lm && [lm respondsToSelector:addTmpSel] && [lm respondsToSelector:rmTmpSel]) {
                NSUInteger tvLen = tv.textStorage ? tv.textStorage.length : 0;
                if (tvLen > 0 && rawRange.location < tvLen) {
                    NSRange r = rawRange;
                    if (r.location + r.length > tvLen) r.length = tvLen - r.location;
                    @try {
                        if (op == 1 && nameCopy) {
                            if (valKeep) ((void (*)(id, SEL, id, id, NSRange))objc_msgSend)(lm, addTmpSel, nameCopy, valKeep, r);
                            else ((void (*)(id, SEL, id, NSRange))objc_msgSend)(lm, rmTmpSel, nameCopy, r);
                        } else if (op == 2 && nameCopy) {
                            ((void (*)(id, SEL, id, NSRange))objc_msgSend)(lm, rmTmpSel, nameCopy, r);
                        } else if (op == 3 && [lm respondsToSelector:setTmpSel]) {
                            ((void (*)(id, SEL, id, NSRange))objc_msgSend)(lm, setTmpSel, (attrsCopy ?: @{}), r);
                        }
                        [lm invalidateDisplayForCharacterRange:r];
                    } @catch (NSException *ex) { (void)ex; }
                }
                continue;
            }
            Encore15PendingRenderOp *item = [Encore15PendingRenderOp new];
            item.op = op;
            item.range = rawRange;
            item.name = nameCopy;
            item.value = valKeep;
            item.attrs = attrsCopy;
            NSMutableArray<Encore15PendingRenderOp *> *ops = objc_getAssociatedObject(tv, kEncore15TVPendingRenderOpsKey);
            if (!ops) {
                ops = [NSMutableArray arrayWithCapacity:16];
                objc_setAssociatedObject(tv, kEncore15TVPendingRenderOpsKey, ops, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            }
            [ops addObject:item];
            NSNumber *sched = objc_getAssociatedObject(tv, kEncore15TVRenderScheduledKey);
            if (!sched.boolValue) {
                objc_setAssociatedObject(tv, kEncore15TVRenderScheduledKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                __weak UITextView *weakTV = tv;
                dispatch_async(dispatch_get_main_queue(), ^{
                    encore15_flush_pending_ts_render_ops(weakTV);
                });
            }
        }
    };
    if ([NSThread isMainThread]) enqueue();
    else dispatch_async(dispatch_get_main_queue(), enqueue);
}

static void encore15_nudge_tlm_views(id tlm, const char *tag) {
    NSArray<UITextView *> *views = encore15_copy_tvs_for_owner(tlm, kEncore15TLMTextViewsKey);
    if (views.count == 0) return;
    (void)tag;
    void (^schedule)(void) = ^{
        for (UITextView *tv in views) {
            NSNumber *sched = objc_getAssociatedObject(tv, kEncore15TVNudgeScheduledKey);
            if (sched.boolValue) continue;
            objc_setAssociatedObject(tv, kEncore15TVNudgeScheduledKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            __weak UITextView *weakTV = tv;
            dispatch_async(dispatch_get_main_queue(), ^{
                UITextView *strongTV = weakTV;
                if (!strongTV) return;
                objc_setAssociatedObject(strongTV, kEncore15TVNudgeScheduledKey, @NO, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                encore15_notify_tv_height_change(strongTV, NO);
            });
        }
    };
    if ([NSThread isMainThread]) schedule();
    else dispatch_async(dispatch_get_main_queue(), schedule);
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
            encore15_register_tv_for_tlm(tlm, tv);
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
        if (savedTLM) {
            objc_setAssociatedObject(res, kEncore15TLMKey, savedTLM, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            encore15_register_tv_for_tlm(savedTLM, res);
        }
        if (savedTCS) {
            objc_setAssociatedObject(res, kEncore15TCSKey, savedTCS, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            encore15_register_tv_for_tcs(savedTCS, res);
        }
    }
    return res;
}

static void encore15_tv_setAttributedText(UITextView *self, SEL _cmd, NSAttributedString *attr) {
    BOOL isMain = [NSThread isMainThread];
    BOOL isTK2 = (objc_getAssociatedObject(self, kEncore15TLMKey) != nil);
    NSString *oldStr = nil;
    NSAttributedString *effectiveAttr = attr;
    SEL rmTmpSel = sel_registerName("removeTemporaryAttribute:forCharacterRange:");
    BOOL hasTemp = (self.layoutManager && [self.layoutManager respondsToSelector:rmTmpSel]);
    if (isMain && isTK2 && self.textStorage.length > 0) {
        oldStr = [self.textStorage.string copy];
        // 在无 temporaryAttributes 的 textStorage 淡入路径下，同消息流式追加时保留旧前缀尾部正在进行的半透明淡入前景色，防止每次吐词闪黑
        if (!hasTemp && attr.length > oldStr.length && [attr.string hasPrefix:oldStr]) {
            NSUInteger oldLen = oldStr.length;
            NSUInteger scanStart = (oldLen > 240) ? (oldLen - 240) : 0;
            NSRange scanRange = NSMakeRange(scanStart, oldLen - scanStart);
            __block NSMutableAttributedString *patched = nil;
            [self.textStorage enumerateAttribute:NSForegroundColorAttributeName
                                         inRange:scanRange
                                         options:0
                                      usingBlock:^(id val, NSRange r, BOOL *stop) {
                (void)stop;
                if (![val isKindOfClass:[UIColor class]]) return;
                CGFloat a = 1.0;
                if (![(UIColor *)val getRed:NULL green:NULL blue:NULL alpha:&a]) {
                    [(UIColor *)val getWhite:NULL alpha:&a];
                }
                if (a < 0.99) {
                    if (!patched) patched = [attr mutableCopy];
                    [patched addAttribute:NSForegroundColorAttributeName value:val range:r];
                }
            }];
            if (patched) {
                effectiveAttr = patched;
            }
        }
    }
    if (gEncore15OrigTVSetAttr) {
        gEncore15OrigTVSetAttr(self, _cmd, effectiveAttr);
    }
    static BOOL inSetAttr = NO;
    if (inSetAttr || !isMain) return;
    inSetAttr = YES;
    @try {
        NSUInteger newLen = self.textStorage.length;
        if (isTK2 && self.layoutManager && newLen > 0) {
            if (hasTemp) {
                // 同一条消息流式追加时保留旧前缀正在进行的淡入临时属性，避免语音逐词揭示时文字闪跳顿挫
                BOOL isAppend = (oldStr.length > 0 && newLen > oldStr.length &&
                                 [self.textStorage.string hasPrefix:oldStr]);
                NSRange clearRange = isAppend
                    ? NSMakeRange(oldStr.length, newLen - oldStr.length)
                    : NSMakeRange(0, newLen);
                if (clearRange.length > 0) {
                    @try {
                        ((void (*)(id, SEL, id, NSRange))objc_msgSend)(
                            self.layoutManager, rmTmpSel, NSForegroundColorAttributeName, clearRange
                        );
                    } @catch (NSException *ex) { (void)ex; }
                }
            }
        }
        encore15_notify_tv_height_change(self, NO);
    } @finally {
        inSetAttr = NO;
    }
}

static void encore15_tcs_setAttributedString(id self, SEL _cmd, NSAttributedString *attr) {
    if (gEncore15OrigTCSSetAttr) {
        gEncore15OrigTCSSetAttr(self, _cmd, attr);
    }
    encore15_sync_tcs_to_views(self, attr, "setAttr");
}

static void encore15_tcs_setTextStorage(id self, SEL _cmd, id ts) {
    if (gEncore15OrigTCSSetTextStorage) {
        gEncore15OrigTCSSetTextStorage(self, _cmd, ts);
    }
    encore15_sync_tcs_to_views(self, nil, "setTS");
}

static void encore15_tcs_performEditingTransaction(id self, SEL _cmd, void (^transaction)(void)) {
    if (gEncore15OrigTCSPerformEdit) {
        gEncore15OrigTCSPerformEdit(self, _cmd, transaction);
    } else if (transaction) {
        transaction();
    }
    encore15_sync_tcs_to_views(self, nil, "editTx");
}

static void encore15_tlm_addRenderAttr(id self, SEL _cmd, id name, id value, id range) {
    if (gEncore15OrigTLMAddRenderAttr) {
        gEncore15OrigTLMAddRenderAttr(self, _cmd, name, value, range);
    }
    encore15_apply_tlm_render_op(self, 1, name, value, nil, range, "addRender");
}

static void encore15_tlm_removeRenderAttr(id self, SEL _cmd, id name, id range) {
    if (gEncore15OrigTLMRemoveRenderAttr) {
        gEncore15OrigTLMRemoveRenderAttr(self, _cmd, name, range);
    }
    encore15_apply_tlm_render_op(self, 2, name, nil, nil, range, "rmRender");
}

static void encore15_tlm_setRenderAttrs(id self, SEL _cmd, id attrs, id range) {
    if (gEncore15OrigTLMSetRenderAttrs) {
        gEncore15OrigTLMSetRenderAttrs(self, _cmd, attrs, range);
    }
    encore15_apply_tlm_render_op(self, 3, nil, nil, attrs, range, "setRender");
}

static void encore15_tlm_invalidateLayoutForRange(id self, SEL _cmd, id range) {
    if (gEncore15OrigTLMInvalidateRange) {
        gEncore15OrigTLMInvalidateRange(self, _cmd, range);
    }
    encore15_nudge_tlm_views(self, "invalRange");
}

static void encore15_cv_reconfigureItemsAtIndexPaths(UICollectionView *self, SEL _cmd, NSArray<NSIndexPath *> *indexPaths) {
    if (gEncore15OrigCVReconfigure) {
        gEncore15OrigCVReconfigure(self, _cmd, indexPaths);
    }
    if (indexPaths.count > 0 && [NSThread isMainThread] && self.window) {
        encore15_schedule_cv_self_sizing(self, indexPaths);
    }
}

static void encore15_cell_invalidateIntrinsicContentSize(UICollectionViewCell *self, SEL _cmd) {
    if (gEncore15OrigCellInvalidateIntrinsic) {
        gEncore15OrigCellInvalidateIntrinsic(self, _cmd);
    }
    if (gEncore15InSelfSizingFlush || ![NSThread isMainThread] || !self.window) return;
    UICollectionView *cv = nil;
    UIView *cur = self.superview;
    for (int depth = 0; cur && depth < 5; depth++, cur = cur.superview) {
        if ([cur isKindOfClass:[UICollectionView class]]) {
            cv = (UICollectionView *)cur;
            break;
        }
    }
    if (!cv) return;
    NSIndexPath *ip = [cv indexPathForCell:self];
    if (ip) {
        encore15_schedule_cv_self_sizing(cv, @[ip]);
    }
}

// iOS 15 SwiftUI 不调用 UIViewRepresentable.sizeThatFits(_:uiView:context:)，
// LightweightTextView / StreamingParagraphTextView 继承自 UIView 且仅实现 sizeThatFits: 未覆写 intrinsicContentSize，
// 导致 CardBlockView 等卡片要么被撑爆成 10000pt、要么塌成 0x0 / 被 _UIInheritedView 半行裁断。
static CGFloat encore15_lw_measure_width(UIView *view) {
    if (view.bounds.size.width > 20.0 && view.bounds.size.width < 9990.0) {
        return view.bounds.size.width;
    }
    CGFloat fallbackW = 0;
    UIView *cur = view.superview;
    for (int depth = 0; cur && depth < 10; depth++, cur = cur.superview) {
        CGFloat cw = cur.bounds.size.width;
        if (cw <= 40.0 || cw >= 9990.0) continue;
        const char *cname = object_getClassName(cur);
        if ([cur isKindOfClass:[UICollectionViewCell class]] ||
            (cname && (strstr(cname, "HostingView") || strstr(cname, "HostingContentView")))) {
            // 卡片容器内部通常有 12pt 左右边距（如 CardBlockView padding=12）
            return MAX(40.0, cw - 24.0);
        }
        if (fallbackW <= 0 && (!cname || !strstr(cname, "PlatformViewHost"))) {
            fallbackW = cw;
        }
    }
    if (fallbackW > 40.0) return fallbackW;
    return MAX(120.0, UIScreen.mainScreen.bounds.size.width - 72.0);
}

static CGSize encore15_lw_intrinsicContentSize(UIView *self, SEL _cmd) {
    (void)_cmd;
    CGFloat w = encore15_lw_measure_width(self);
    CGSize fit = [self sizeThatFits:CGSizeMake(w, 10000.0)];
    objc_setAssociatedObject(self, kEncore15LWLastWKey, @(w), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (isfinite(fit.height) && fit.height > 0.5 && fit.height < 9990.0) {
        CGFloat outW = (isfinite(fit.width) && fit.width > 0.5 && fit.width < 9990.0)
            ? ceil(MIN(fit.width, w))
            : w;
        return CGSizeMake(outW, ceil(fit.height));
    }
    return CGSizeMake(UIViewNoIntrinsicMetric, UIViewNoIntrinsicMetric);
}

static void encore15_lw_notify_resize(UIView *self, BOOL force) {
    if (!self || ![NSThread isMainThread]) return;
    if (!force) {
        CGFloat bw = self.bounds.size.width;
        if (bw <= 20.0 || bw >= 9990.0) return;
        NSNumber *lastWNum = objc_getAssociatedObject(self, kEncore15LWLastWKey);
        CGFloat lastW = lastWNum ? lastWNum.doubleValue : 0;
        CGSize fit = [self sizeThatFits:CGSizeMake(bw, 10000.0)];
        BOOL widthChanged = (lastW <= 0 || fabs(bw - lastW) > 1.5);
        BOOL heightMismatch = (isfinite(fit.height) && fit.height > 0.5 && fit.height < 9990.0 &&
                               fabs(ceil(fit.height) - self.bounds.size.height) > 3.0);
        if (!widthChanged && !heightMismatch) return;
        NSString *stateKey = [NSString stringWithFormat:@"%ldx%ld->%ld",
            (long)llround(bw), (long)llround(self.bounds.size.height), (long)llround(fit.height)];
        NSString *prevKey = objc_getAssociatedObject(self, kEncore15LWLastStateKey);
        if (prevKey && [prevKey isEqualToString:stateKey]) return;
        objc_setAssociatedObject(self, kEncore15LWLastStateKey, stateKey, OBJC_ASSOCIATION_COPY_NONATOMIC);
    } else {
        objc_setAssociatedObject(self, kEncore15LWLastStateKey, nil, OBJC_ASSOCIATION_COPY_NONATOMIC);
    }
    [self invalidateIntrinsicContentSize];
    UICollectionViewCell *cell = nil;
    UICollectionView *cv = nil;
    UIView *cur = self.superview;
    for (int depth = 0; cur && depth < 14; depth++, cur = cur.superview) {
        const char *cname = object_getClassName(cur);
        if (cname && (strstr(cname, "HostingView") || strstr(cname, "HostingContentView") || strstr(cname, "PlatformViewHost"))) {
            [cur invalidateIntrinsicContentSize];
            [cur setNeedsLayout];
        }
        if (!cell && [cur isKindOfClass:[UICollectionViewCell class]]) {
            cell = (UICollectionViewCell *)cur;
        } else if ([cur isKindOfClass:[UICollectionView class]]) {
            cv = (UICollectionView *)cur;
            break;
        }
    }
    if (cell && cv && cv.window) {
        NSIndexPath *ip = [cv indexPathForCell:cell];
        if (ip) {
            encore15_schedule_cv_self_sizing(cv, @[ip]);
        }
    }
}

static void encore15_lw_layoutSubviews(UIView *self, SEL _cmd) {
    if (gEncore15OrigLWLayoutSubviews) {
        gEncore15OrigLWLayoutSubviews(self, _cmd);
    }
    if (!gEncore15InSelfSizingFlush && self.window) {
        encore15_lw_notify_resize(self, NO);
    }
}

static void encore15_lw_textStorageDidProcessEditing(UIView *self, SEL _cmd, id note) {
    if (gEncore15OrigLWTextStorageDidEdit) {
        gEncore15OrigLWTextStorageDidEdit(self, _cmd, note);
    }
    encore15_lw_notify_resize(self, YES);
}

static void encore15_sptv_layoutSubviews(UIView *self, SEL _cmd) {
    if (gEncore15OrigSPTVLayoutSubviews) {
        gEncore15OrigSPTVLayoutSubviews(self, _cmd);
    }
    if (!gEncore15InSelfSizingFlush && self.window) {
        encore15_lw_notify_resize(self, NO);
    }
}

static void encore15_install_lightweight_text_fix(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        SEL icSel = @selector(intrinsicContentSize);
        Method uiViewICM = class_getInstanceMethod([UIView class], icSel);
        const char *icTypes = uiViewICM ? method_getTypeEncoding(uiViewICM) : "{CGSize=dd}@:";
        Class lwCls = objc_getClass("_TtC77googlemac_Shared_Gemini_UI_Components_LightweightTextView_LightweightTextView19LightweightTextView");
        if (lwCls) {
            class_addMethod(lwCls, icSel, (IMP)encore15_lw_intrinsicContentSize, icTypes);
            Method mLayout = class_getInstanceMethod(lwCls, @selector(layoutSubviews));
            if (mLayout) {
                IMP orig = method_getImplementation(mLayout);
                if (orig && orig != (IMP)encore15_lw_layoutSubviews) {
                    gEncore15OrigLWLayoutSubviews = (void (*)(UIView *, SEL))orig;
                    method_setImplementation(mLayout, (IMP)encore15_lw_layoutSubviews);
                }
            }
            Method mEdit = class_getInstanceMethod(lwCls, sel_registerName("textStorageDidProcessEditing:"));
            if (mEdit) {
                IMP orig = method_getImplementation(mEdit);
                if (orig && orig != (IMP)encore15_lw_textStorageDidProcessEditing) {
                    gEncore15OrigLWTextStorageDidEdit = (void (*)(UIView *, SEL, id))orig;
                    method_setImplementation(mEdit, (IMP)encore15_lw_textStorageDidProcessEditing);
                }
            }
        }
        Class spCls = objc_getClass("_TtC52googlemac_Shared_Gemini_UI_Cells_Paragraph_Paragraph26StreamingParagraphTextView");
        if (spCls) {
            class_addMethod(spCls, icSel, (IMP)encore15_lw_intrinsicContentSize, icTypes);
            Method mLayout = class_getInstanceMethod(spCls, @selector(layoutSubviews));
            if (mLayout) {
                IMP orig = method_getImplementation(mLayout);
                if (orig && orig != (IMP)encore15_sptv_layoutSubviews) {
                    gEncore15OrigSPTVLayoutSubviews = (void (*)(UIView *, SEL))orig;
                    method_setImplementation(mLayout, (IMP)encore15_sptv_layoutSubviews);
                }
            }
        }
    });
}

static void encore15_cell_layoutSubviews(UICollectionViewCell *self, SEL _cmd) {
    if (gEncore15OrigCellLayoutSubviews) {
        gEncore15OrigCellLayoutSubviews(self, _cmd);
    }
    if (gEncore15InSelfSizingFlush || ![NSThread isMainThread] || !self.window) return;
    UIView *hv = encore15_find_hosting_view(self.contentView, 0);
    if (!hv || hv.bounds.size.width <= 10.0) return;
    CGFloat fitH = encore15_hosting_fit_height(hv, hv.bounds.size.width);
    if (fitH <= 0 || fabs(fitH - hv.bounds.size.height) <= 4.0) return;
    // 防循环：记录上次尝试的 (boundsH, fitH) 组合，同一状态最多触发一次自增高
    CGSize curPair = CGSizeMake(round(hv.bounds.size.height), round(fitH));
    NSValue *prevVal = objc_getAssociatedObject(self, kEncore15CellLastFitKey);
    if (prevVal && CGSizeEqualToSize(prevVal.CGSizeValue, curPair)) return;
    objc_setAssociatedObject(self, kEncore15CellLastFitKey, [NSValue valueWithCGSize:curPair], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    UICollectionView *cv = nil;
    UIView *cur = self.superview;
    for (int depth = 0; cur && depth < 5; depth++, cur = cur.superview) {
        if ([cur isKindOfClass:[UICollectionView class]]) {
            cv = (UICollectionView *)cur;
            break;
        }
    }
    if (!cv) return;
    NSIndexPath *ip = [cv indexPathForCell:self];
    if (ip) {
        encore15_schedule_cv_self_sizing(cv, @[ip]);
    }
}

static BOOL encore15_obj_responds_safe(id obj, SEL sel) {
    if (!obj || !sel) return NO;
    Class cls = object_getClass(obj);
    return cls ? class_respondsToSelector(cls, sel) : NO;
}

static void encore15_voice_captions_setDelegate(id self, SEL _cmd, id delegate) {
    if (!gEncore15OrigVoiceCaptionsSetDelegate) return;
    SEL reqSel = sel_registerName("voiceCaptionsDataDidChange");
    if (delegate && !encore15_obj_responds_safe(delegate, reqSel)) {
        gEncore15OrigVoiceCaptionsSetDelegate(self, _cmd, nil);
        return;
    }
    gEncore15OrigVoiceCaptionsSetDelegate(self, _cmd, delegate);
}

static void encore15_voice_captions_notifyDataChange(id self, SEL _cmd) {
    if (!gEncore15OrigVoiceCaptionsNotify) return;
    SEL delSel = sel_registerName("delegate");
    SEL reqSel = sel_registerName("voiceCaptionsDataDidChange");
    id d = encore15_obj_responds_safe(self, delSel) ? ((id (*)(id, SEL))objc_msgSend)(self, delSel) : nil;
    if (d && !encore15_obj_responds_safe(d, reqSel)) {
        return;
    }
    gEncore15OrigVoiceCaptionsNotify(self, _cmd);
}

static void encore15_voice_captions_handleWord(id self, SEL _cmd, double duration, id startTime) {
    if (!gEncore15OrigVoiceCaptionsHandleWord) return;
    SEL delSel = sel_registerName("delegate");
    SEL reqSel = sel_registerName("voiceCaptionsDataSource:didUpdatePlaybackStatusWithIsPlaying:currentSegmentDuration:");
    id d = encore15_obj_responds_safe(self, delSel) ? ((id (*)(id, SEL))objc_msgSend)(self, delSel) : nil;
    if (d && !encore15_obj_responds_safe(d, reqSel)) {
        return;
    }
    gEncore15OrigVoiceCaptionsHandleWord(self, _cmd, duration, startTime);
}

static void encore15_install_voice_captions_guard(void) {
    Class vcCls = objc_getClass("ROBConvModeVoiceCaptionsDataSourceImpl");
    if (!vcCls) return;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        Method mSet = class_getInstanceMethod(vcCls, sel_registerName("setDelegate:"));
        if (mSet) {
            IMP orig = method_getImplementation(mSet);
            if (orig && orig != (IMP)encore15_voice_captions_setDelegate) {
                gEncore15OrigVoiceCaptionsSetDelegate = (void (*)(id, SEL, id))orig;
                method_setImplementation(mSet, (IMP)encore15_voice_captions_setDelegate);
            }
        }
        Method mNotify = class_getInstanceMethod(vcCls, sel_registerName("notifyDataChange"));
        if (mNotify) {
            IMP orig = method_getImplementation(mNotify);
            if (orig && orig != (IMP)encore15_voice_captions_notifyDataChange) {
                gEncore15OrigVoiceCaptionsNotify = (void (*)(id, SEL))orig;
                method_setImplementation(mNotify, (IMP)encore15_voice_captions_notifyDataChange);
            }
        }
        Method mWord = class_getInstanceMethod(vcCls, sel_registerName("handleDisplayedWordOnMainThreadWithDuration:segmentStartTime:"));
        if (mWord) {
            IMP orig = method_getImplementation(mWord);
            if (orig && orig != (IMP)encore15_voice_captions_handleWord) {
                gEncore15OrigVoiceCaptionsHandleWord = (void (*)(id, SEL, double, id))orig;
                method_setImplementation(mWord, (IMP)encore15_voice_captions_handleWord);
            }
        }
    });
}

// 判断一个 CALayer 是否承载真实可见绘制内容（用于过滤 iOS 15 SwiftUI 产生的透明全屏空图层）
static BOOL encore15_layer_has_visible_content(CALayer *layer) {
    if (!layer || layer.hidden || layer.opacity < 0.01f) return NO;
    if (layer.contents != nil) return YES;
    if (layer.backgroundColor && CGColorGetAlpha(layer.backgroundColor) > 0.01) return YES;
    if (layer.borderWidth > 0.01 && layer.borderColor && CGColorGetAlpha(layer.borderColor) > 0.01) return YES;
    return NO;
}

static BOOL encore15_hosting_has_real_layer_hit(UIView *hostView, CGPoint ptInHost) {
    CALayer *rootLayer = hostView.layer;
    if (!rootLayer) return NO;
    NSArray<CALayer *> *subs = rootLayer.sublayers;
    for (CALayer *sub in subs) {
        if (sub.hidden || sub.opacity < 0.01f) continue;
        if ([sub.delegate isKindOfClass:[UIView class]]) continue;
        CALayer *hitLayer = [sub hitTest:ptInHost];
        if (!hitLayer || hitLayer.delegate != nil) continue;
        if (encore15_layer_has_visible_content(hitLayer)) {
            CGRect b = hitLayer.bounds;
            // 排除覆盖几乎整屏的透明/大面积背景占位层
            if (b.size.width < 380.0 || b.size.height < 500.0) {
                return YES;
            }
        }
    }
    return NO;
}

// iOS 15 SwiftUI 在 UIHostingPassthroughView 下会生成全屏 _UIInheritedView / PlatformViewHost / 透明 CALayer，
// 导致语音聊天叠加层截留全屏滑动触摸事件，底下聊天列表无法向下滑动。
static UIView *encore15_passthrough_hitTest(UIView *self, SEL _cmd, CGPoint point, UIEvent *event) {
    if (!gEncore15OrigPassthroughHitTest) return nil;
    UIView *hit = gEncore15OrigPassthroughHitTest(self, _cmd, point, event);
    if (!hit) return nil;
    if (hit == self) return nil;
    const char *cname = object_getClassName(hit);
    BOOL shouldPass = NO;
    if ([hit isKindOfClass:[UIControl class]] ||
        [hit isKindOfClass:[UITextView class]] ||
        [hit isKindOfClass:[UITextField class]] ||
        [hit isKindOfClass:[UIScrollView class]]) {
        shouldPass = NO;
    } else if (cname && strstr(cname, "_UIInheritedView")) {
        // _UIInheritedView 为 SwiftUI 纯几何包装视图，停在它自身说明子视图均未接受触摸
        shouldPass = YES;
    } else if (cname && strstr(cname, "PlatformViewHost")) {
        // iOS 15 PlatformViewHost 包裹的 UIKit 视图拒绝触摸时会错误回退返回 PlatformViewHost 自身
        shouldPass = YES;
        for (UIView *sub in hit.subviews) {
            if (sub.hidden || sub.alpha < 0.01 || !sub.userInteractionEnabled) continue;
            CGPoint p = [self convertPoint:point toView:sub];
            if ([sub hitTest:p withEvent:event] != nil) {
                shouldPass = NO;
                break;
            }
        }
    } else if (cname && strstr(cname, "HostingView")) {
        CGPoint ptInHost = [self convertPoint:point toView:hit];
        if (!encore15_hosting_has_real_layer_hit(hit, ptInHost)) {
            shouldPass = YES;
        }
    }
    return shouldPass ? nil : hit;
}

static void encore15_install_passthrough_hit_test_fix(void) {
    Class ptCls = objc_getClass("_TtC81googlemac_iPhone_Gemini_Shared_Live_Input_Implementation_UIHostingPassthroughView24UIHostingPassthroughView");
    if (!ptCls) return;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        Method mHit = class_getInstanceMethod(ptCls, @selector(hitTest:withEvent:));
        if (mHit) {
            IMP orig = method_getImplementation(mHit);
            if (orig && orig != (IMP)encore15_passthrough_hitTest) {
                gEncore15OrigPassthroughHitTest = (UIView *(*)(UIView *, SEL, CGPoint, UIEvent *))orig;
                method_setImplementation(mHit, (IMP)encore15_passthrough_hitTest);
            }
        }
    });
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
            IMP orig = method_getImplementation(initM);
            if (orig && orig != (IMP)encore15_tv_initWithFrame_textContainer) {
                gEncore15OrigTVInit = (encore15_tv_init_fn)orig;
                method_setImplementation(initM, (IMP)encore15_tv_initWithFrame_textContainer);
            }
        }
        Method setTvAttrM = class_getInstanceMethod([UITextView class], @selector(setAttributedText:));
        if (setTvAttrM) {
            IMP orig = method_getImplementation(setTvAttrM);
            if (orig && orig != (IMP)encore15_tv_setAttributedText) {
                gEncore15OrigTVSetAttr = (void (*)(id, SEL, NSAttributedString *))orig;
                method_setImplementation(setTvAttrM, (IMP)encore15_tv_setAttributedText);
            }
        }
        SEL initUsingSel = sel_registerName("initUsingTextLayoutManager:");
        if (!class_getInstanceMethod([UITextView class], initUsingSel)) {
            class_addMethod([UITextView class], initUsingSel, (IMP)encore15_tv_initUsingTextLayoutManager, "@@:B");
        }
        Class tcsCls = objc_getClass("NSTextContentStorage");
        if (tcsCls) {
            Method setAttrM = class_getInstanceMethod(tcsCls, sel_registerName("setAttributedString:"));
            if (setAttrM) {
                IMP orig = method_getImplementation(setAttrM);
                if (orig && orig != (IMP)encore15_tcs_setAttributedString) {
                    gEncore15OrigTCSSetAttr = (void (*)(id, SEL, NSAttributedString *))orig;
                    method_setImplementation(setAttrM, (IMP)encore15_tcs_setAttributedString);
                }
            }
            Method setTSM = class_getInstanceMethod(tcsCls, sel_registerName("setTextStorage:"));
            if (setTSM) {
                IMP orig = method_getImplementation(setTSM);
                if (orig && orig != (IMP)encore15_tcs_setTextStorage) {
                    gEncore15OrigTCSSetTextStorage = (void (*)(id, SEL, id))orig;
                    method_setImplementation(setTSM, (IMP)encore15_tcs_setTextStorage);
                }
            }
            Method editM = class_getInstanceMethod(tcsCls, sel_registerName("performEditingTransactionUsingBlock:"));
            if (editM) {
                IMP orig = method_getImplementation(editM);
                if (orig && orig != (IMP)encore15_tcs_performEditingTransaction) {
                    gEncore15OrigTCSPerformEdit = (void (*)(id, SEL, void (^)(void)))orig;
                    method_setImplementation(editM, (IMP)encore15_tcs_performEditingTransaction);
                }
            }
        }
        Class tlmCls = objc_getClass("NSTextLayoutManager");
        if (tlmCls) {
            Method addRM = class_getInstanceMethod(tlmCls, sel_registerName("addRenderingAttribute:value:forTextRange:"));
            if (addRM) {
                IMP orig = method_getImplementation(addRM);
                if (orig && orig != (IMP)encore15_tlm_addRenderAttr) {
                    gEncore15OrigTLMAddRenderAttr = (void (*)(id, SEL, id, id, id))orig;
                    method_setImplementation(addRM, (IMP)encore15_tlm_addRenderAttr);
                }
            }
            Method rmRM = class_getInstanceMethod(tlmCls, sel_registerName("removeRenderingAttribute:forTextRange:"));
            if (rmRM) {
                IMP orig = method_getImplementation(rmRM);
                if (orig && orig != (IMP)encore15_tlm_removeRenderAttr) {
                    gEncore15OrigTLMRemoveRenderAttr = (void (*)(id, SEL, id, id))orig;
                    method_setImplementation(rmRM, (IMP)encore15_tlm_removeRenderAttr);
                }
            }
            Method setRM = class_getInstanceMethod(tlmCls, sel_registerName("setRenderingAttributes:forTextRange:"));
            if (setRM) {
                IMP orig = method_getImplementation(setRM);
                if (orig && orig != (IMP)encore15_tlm_setRenderAttrs) {
                    gEncore15OrigTLMSetRenderAttrs = (void (*)(id, SEL, id, id))orig;
                    method_setImplementation(setRM, (IMP)encore15_tlm_setRenderAttrs);
                }
            }
            Method invM = class_getInstanceMethod(tlmCls, sel_registerName("invalidateLayoutForRange:"));
            if (invM) {
                IMP orig = method_getImplementation(invM);
                if (orig && orig != (IMP)encore15_tlm_invalidateLayoutForRange) {
                    gEncore15OrigTLMInvalidateRange = (void (*)(id, SEL, id))orig;
                    method_setImplementation(invM, (IMP)encore15_tlm_invalidateLayoutForRange);
                }
            }
        }
        Method reconfM = class_getInstanceMethod([UICollectionView class], sel_registerName("reconfigureItemsAtIndexPaths:"));
        if (reconfM) {
            IMP orig = method_getImplementation(reconfM);
            if (orig && orig != (IMP)encore15_cv_reconfigureItemsAtIndexPaths) {
                gEncore15OrigCVReconfigure = (void (*)(id, SEL, NSArray<NSIndexPath *> *))orig;
                method_setImplementation(reconfM, (IMP)encore15_cv_reconfigureItemsAtIndexPaths);
            }
        }
        // iOS 16+ UICollectionView.selfSizingInvalidation 兼容：仅在 UICollectionViewCell 上覆写 invalidateIntrinsicContentSize（不动 UIView）
        Class cellCls = [UICollectionViewCell class];
        SEL invIntrinsicSel = @selector(invalidateIntrinsicContentSize);
        Method cellInvM = class_getInstanceMethod(cellCls, invIntrinsicSel);
        if (cellInvM) {
            IMP orig = method_getImplementation(cellInvM);
            if (orig && orig != (IMP)encore15_cell_invalidateIntrinsicContentSize) {
                gEncore15OrigCellInvalidateIntrinsic = (void (*)(id, SEL))orig;
                if (!class_addMethod(cellCls, invIntrinsicSel, (IMP)encore15_cell_invalidateIntrinsicContentSize, method_getTypeEncoding(cellInvM))) {
                    method_setImplementation(cellInvM, (IMP)encore15_cell_invalidateIntrinsicContentSize);
                }
            }
        }
        SEL cellLayoutSel = @selector(layoutSubviews);
        Method cellLayoutM = class_getInstanceMethod(cellCls, cellLayoutSel);
        if (cellLayoutM) {
            IMP orig = method_getImplementation(cellLayoutM);
            if (orig && orig != (IMP)encore15_cell_layoutSubviews) {
                gEncore15OrigCellLayoutSubviews = (void (*)(id, SEL))orig;
                if (!class_addMethod(cellCls, cellLayoutSel, (IMP)encore15_cell_layoutSubviews, method_getTypeEncoding(cellLayoutM))) {
                    method_setImplementation(cellLayoutM, (IMP)encore15_cell_layoutSubviews);
                }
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
    encore15_install_voice_captions_guard();
    encore15_install_passthrough_hit_test_fix();
    encore15_install_lightweight_text_fix();
}

// -----------------------------------------------------------------------------
// 13. 按需真机自动验收钩子（仅当沙盒 <TMPDIR>/encore-selfcheck 存在时激活，平时零开销）
//     支持导出视图树关键布局指标与 1x 进程内截屏 PNG，执行后自动清除开关文件。
// -----------------------------------------------------------------------------
static BOOL gEncore15SelfCheckRan = NO;

static void encore15_selfcheck_walk(UIView *v, NSInteger depth, NSMutableString *out,
                                    NSInteger *cells, NSInteger *textViews, NSInteger *anomalies) {
    if (!v || depth > 28) return;
    NSString *cls = NSStringFromClass([v class]) ?: @"";
    BOOL isCell = [v isKindOfClass:[UICollectionViewCell class]] || [v isKindOfClass:[UITableViewCell class]];
    BOOL isText = [v isKindOfClass:[UITextView class]] || [v isKindOfClass:[UILabel class]] ||
                  [cls containsString:@"LightweightTextView"] || [cls containsString:@"ParagraphTextView"] ||
                  [cls containsString:@"StreamingParagraphTextView"];
    BOOL isInteresting = isCell || isText || [v isKindOfClass:[UICollectionView class]] ||
                         [cls containsString:@"CardBlock"] || [cls containsString:@"_EncoreHostingContentView"] ||
                         [cls containsString:@"_UIHostingView"];
    if (isCell) (*cells)++;
    if (isText) (*textViews)++;

    if (isInteresting && !v.hidden && v.alpha > 0.01) {
        CGRect f = v.frame;
        CGSize ic = CGSizeMake(-1, -1);
        if (isText || [cls containsString:@"_EncoreHostingContentView"]) {
            ic = [v intrinsicContentSize];
        }
        NSString *snippet = @"";
        if ([v isKindOfClass:[UILabel class]]) {
            snippet = [(UILabel *)v text] ?: @"";
        } else if ([v isKindOfClass:[UITextView class]]) {
            snippet = [(UITextView *)v text] ?: @"";
        } else if ([v respondsToSelector:@selector(attributedText)]) {
            @try {
                id at = [v valueForKey:@"attributedText"];
                if ([at isKindOfClass:[NSAttributedString class]]) snippet = [(NSAttributedString *)at string] ?: @"";
            } @catch (__unused NSException *e) {}
        } else if ([v respondsToSelector:@selector(text)]) {
            @try {
                id t = [v valueForKey:@"text"];
                if ([t isKindOfClass:[NSString class]]) snippet = (NSString *)t;
            } @catch (__unused NSException *e) {}
        }
        if (snippet.length > 0) {
            snippet = [[snippet stringByReplacingOccurrencesOfString:@"\n" withString:@" "]
                       stringByReplacingOccurrencesOfString:@"\r" withString:@" "];
            if (snippet.length > 48) snippet = [snippet substringToIndex:48];
        }

        NSMutableString *flags = [NSMutableString string];
        if (f.size.height >= 9000.0 || f.size.width >= 9000.0) {
            [flags appendString:@" [ANOMALY:EXPLODED_SIZE]"];
            (*anomalies)++;
        }
        if (isText && snippet.length > 0) {
            if (f.size.width <= 1.0 || f.size.height <= 1.0) {
                [flags appendString:@" [ANOMALY:ZERO_SIZE]"];
                (*anomalies)++;
            } else if (f.size.width > 10.0) {
                CGSize fit = [v sizeThatFits:CGSizeMake(f.size.width, CGFLOAT_MAX)];
                if (fit.height > 1.0 && fit.height < 9000.0 && fit.height > f.size.height + 12.0) {
                    [flags appendFormat:@" [ANOMALY:CLIPPED fitH=%.1f]", fit.height];
                    (*anomalies)++;
                }
            }
        }
        if (out.length < 32000) {
            [out appendFormat:@"%*s%s frame=(%.1f,%.1f %.1fx%.1f) ic=(%.1f,%.1f) clip=%d%s%s%s\n",
             (int)(depth * 2), "", cls.UTF8String,
             f.origin.x, f.origin.y, f.size.width, f.size.height,
             ic.width, ic.height, (int)v.clipsToBounds,
             snippet.length ? " txt=\"" : "", snippet.UTF8String, snippet.length ? "\"" : ""];
            if (flags.length > 0) {
                [out appendFormat:@"%*s  !%s\n", (int)(depth * 2), "", flags.UTF8String];
            }
        }
    }
    for (UIView *sub in v.subviews) {
        encore15_selfcheck_walk(sub, depth + 1, out, cells, textViews, anomalies);
    }
}

static void encore15_selfcheck_execute(NSString *cmd, NSString *flagPath) {
    if (gEncore15SelfCheckRan) return;
    gEncore15SelfCheckRan = YES;
    NSString *tmpDir = NSTemporaryDirectory();
    NSString *logPath = [tmpDir stringByAppendingPathComponent:@"encore_selfcheck.log"];
    NSString *pngPath = [tmpDir stringByAppendingPathComponent:@"encore_selfcheck.png"];

    @try {
        NSMutableArray<UIWindow *> *wins = [NSMutableArray array];
        for (UIScene *sc in UIApplication.sharedApplication.connectedScenes) {
            if (![sc isKindOfClass:[UIWindowScene class]]) continue;
            for (UIWindow *w in ((UIWindowScene *)sc).windows) {
                if (!w.hidden && w.alpha > 0.01 && w.bounds.size.width > 1.0 && w.bounds.size.height > 1.0) {
                    [wins addObject:w];
                }
            }
        }
        UIWindow *keyWin = nil;
        for (UIWindow *w in wins) {
            if (w.isKeyWindow) { keyWin = w; break; }
        }
        if (!keyWin && wins.count > 0) keyWin = wins.lastObject;

        NSMutableString *log = [NSMutableString string];
        [log appendFormat:@"SELFCHECK_CMD: %@\n", cmd];
        [log appendFormat:@"WINDOWS: %lu | KEY_WIN: %@ bounds=%.1fx%.1f\n",
         (unsigned long)wins.count, keyWin ? NSStringFromClass([keyWin class]) : @"NONE",
         keyWin ? keyWin.bounds.size.width : 0.0, keyWin ? keyWin.bounds.size.height : 0.0];

        if (keyWin && keyWin.rootViewController) {
            UIViewController *top = keyWin.rootViewController;
            while (top.presentedViewController) top = top.presentedViewController;
            [log appendFormat:@"ROOT_VC: %@ | TOP_VC: %@\n",
             NSStringFromClass([keyWin.rootViewController class]), NSStringFromClass([top class])];
        }

        NSInteger cells = 0, textViews = 0, anomalies = 0;
        if ([cmd containsString:@"tree"] && keyWin) {
            encore15_selfcheck_walk(keyWin, 0, log, &cells, &textViews, &anomalies);
        }
        [log appendFormat:@"SELFCHECK_SUMMARY: windows=%lu cells=%ld textViews=%ld anomalies=%ld\n",
         (unsigned long)wins.count, (long)cells, (long)textViews, (long)anomalies];

        if ([cmd containsString:@"screenshot"] && keyWin) {
            UIGraphicsImageRendererFormat *fmt = [UIGraphicsImageRendererFormat defaultFormat];
            fmt.scale = 1.0;
            fmt.opaque = YES;
            UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithBounds:keyWin.bounds format:fmt];
            UIImage *img = [renderer imageWithActions:^(UIGraphicsImageRendererContext * __unused ctx) {
                [keyWin drawViewHierarchyInRect:keyWin.bounds afterScreenUpdates:YES];
            }];
            NSData *png = UIImagePNGRepresentation(img);
            if (png.length > 0) {
                [png writeToFile:pngPath atomically:YES];
                [log appendFormat:@"SELFCHECK_PNG: %lu bytes (%.0fx%.0f@1x)\n",
                 (unsigned long)png.length, img.size.width, img.size.height];
            } else {
                [log appendString:@"SELFCHECK_PNG: FAILED\n"];
            }
        }
        [log writeToFile:logPath atomically:YES encoding:NSUTF8StringEncoding error:nil];
    } @catch (NSException *e) {
        NSString *err = [NSString stringWithFormat:@"SELFCHECK_EXCEPTION: %@ | %@\n", e.name, e.reason];
        [err writeToFile:logPath atomically:YES encoding:NSUTF8StringEncoding error:nil];
    }
    [[NSFileManager defaultManager] removeItemAtPath:flagPath error:nil];
}

static void encore15_arm_selfcheck_if_requested(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSString *flagPath = [NSTemporaryDirectory() stringByAppendingPathComponent:@"encore-selfcheck"];
        if (access(flagPath.fileSystemRepresentation, F_OK) != 0) return;
        NSString *raw = [NSString stringWithContentsOfFile:flagPath encoding:NSUTF8StringEncoding error:nil];
        NSString *cmd = [[raw ?: @"tree,screenshot" stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] copy];
        double delaySec = 4.5;
        NSRange wr = [cmd rangeOfString:@"wait="];
        if (wr.location != NSNotFound) {
            double v = [[cmd substringFromIndex:NSMaxRange(wr)] doubleValue];
            if (v >= 0.5 && v <= 20.0) delaySec = v;
        }
        __block id obs = nil;
        obs = [[NSNotificationCenter defaultCenter]
               addObserverForName:UIApplicationDidBecomeActiveNotification
                           object:nil
                            queue:[NSOperationQueue mainQueue]
                       usingBlock:^(__unused NSNotification *n) {
            if (obs) {
                [[NSNotificationCenter defaultCenter] removeObserver:obs];
                obs = nil;
            }
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delaySec * NSEC_PER_SEC)),
                           dispatch_get_main_queue(), ^{
                encore15_selfcheck_execute(cmd, flagPath);
            });
        }];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((delaySec + 2.0) * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            encore15_selfcheck_execute(cmd, flagPath);
        });
    });
}

__attribute__((constructor))
static void encore15_install_runtime_shims(void) {
    if (NSProcessInfo.processInfo.operatingSystemVersion.majorVersion != 15) return;
    encore15_install_all();
    // 兜底延迟加载的框架（如 UserNotifications / WebKit）
    dispatch_async(dispatch_get_main_queue(), ^{
        encore15_install_all();
        encore15_arm_selfcheck_if_requested();
    });
}
