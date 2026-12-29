// An app of its own for what needs one: a window, WebKit's processes, a bundle without purpose strings. Built and started by scripts/test_device_checks.py,
// twice, because the second start looks for what the first one stored. Writes a line for each check.
#import <UIKit/UIKit.h>
#import <WebKit/WebKit.h>
#include <dlfcn.h>
#include <objc/message.h>
#include <objc/runtime.h>

static NSString *const kOut = @"/private/var/tmp/encore-checks.txt";
static int waiting;
static void say(NSString *name, BOOL ok, NSString *detail) {
    dispatch_async(dispatch_get_main_queue(), ^{
        NSFileHandle *f = [NSFileHandle fileHandleForWritingAtPath:kOut]; [f seekToEndOfFile];
        [f writeData:[[NSString stringWithFormat:@"%@ %@%@%@\n", ok ? @"PASS" : @"FAIL", name, detail.length ? @": " : @"", detail ?: @""] dataUsingEncoding:NSUTF8StringEncoding]]; [f closeFile];
        if (--waiting == 0) { [@"" writeToFile:[kOut stringByAppendingString:@".done"] atomically:YES encoding:NSUTF8StringEncoding error:nil]; exit(0); }
    });
}
#define CLS(name) objc_getClass(name)
#define SEND(type, object, sel, ...) ((type)objc_msgSend)(object, sel_registerName(sel), ##__VA_ARGS__)

// ---- WebKit: two named stores and the default one
@interface WKWebsiteDataStore (Named)
+ (instancetype)dataStoreForIdentifier:(NSUUID *)identifier;
+ (void)fetchAllDataStoreIdentifiers:(void (^)(NSArray<NSUUID *> *))done;
+ (void)removeDataStoreForIdentifier:(NSUUID *)identifier completionHandler:(void (^)(NSError *))done;
@end
static NSString *valueIn(NSArray<NSHTTPCookie *> *cookies) { for (NSHTTPCookie *c in cookies) if ([c.name isEqual:@"encore"]) return c.value; return nil; }
static NSString *files(void) {
    NSURL *library = [NSFileManager.defaultManager URLsForDirectory:NSLibraryDirectory inDomains:NSUserDomainMask].firstObject; NSMutableArray *out = [NSMutableArray array];
    for (NSString *f in [NSFileManager.defaultManager enumeratorAtPath:[library URLByAppendingPathComponent:@"WebKit/WebsiteDataStore"].path]) if (f.pathComponents.count > 2 && [f containsString:@"ookie"]) [out addObject:f];
    return [NSString stringWithFormat:@"%@ %@", library.path, [out componentsJoinedByString:@","]];
}
static void stores(BOOL second) {
    NSUUID *a = [[NSUUID alloc] initWithUUIDString:@"E0C0AE00-0000-4000-8000-00000000000A"], *b = [[NSUUID alloc] initWithUUIDString:@"E0C0AE00-0000-4000-8000-00000000000B"];
    WKWebsiteDataStore *one = [WKWebsiteDataStore dataStoreForIdentifier:a], *two = [WKWebsiteDataStore dataStoreForIdentifier:b], *own = WKWebsiteDataStore.defaultDataStore;
    waiting++;
    say(@"stores are three", one && two && one != two && one != own && one == [WKWebsiteDataStore dataStoreForIdentifier:a] && one.persistent, one.persistent ? @"kept" : @"not kept");
    waiting++;
    void (^look)(NSString *, NSString *, void (^)(void)) = ^(NSString *wantA, NSString *wantB, void (^then)(void)) {
        [one.httpCookieStore getAllCookies:^(NSArray *ca) { [two.httpCookieStore getAllCookies:^(NSArray *cb) { [own.httpCookieStore getAllCookies:^(NSArray *cd) {
            NSString *va = valueIn(ca), *vb = valueIn(cb), *vd = valueIn(cd);
            say(second ? @"cookies after a relaunch" : @"cookies are apart", (va == wantA || [va isEqual:wantA]) && (vb == wantB || [vb isEqual:wantB]) && !vd, [NSString stringWithFormat:@"a=%@ b=%@ default=%@", va, vb, vd]);
            BOOL control = NO; for (NSHTTPCookie *c in cd) control |= [c.name isEqual:@"control"];
            waiting++; say(@"control: default store", control, files());
            then();
        }]; }]; }];
    };
    // WebKit reads what is stored when a web view uses the store, not when only its cookies are asked for.
    static NSMutableArray *views; views = [NSMutableArray array];
    for (WKWebsiteDataStore *store in @[one, two, own]) {
        WKWebViewConfiguration *configuration = [WKWebViewConfiguration new]; configuration.websiteDataStore = store;
        WKWebView *view = [[WKWebView alloc] initWithFrame:CGRectMake(0, 0, 10, 10) configuration:configuration];
        [view loadHTMLString:@"<p>x</p>" baseURL:[NSURL URLWithString:@"https://example.com/"]]; [views addObject:view];
    }
    if (second) {
        waiting += 2;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 3 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ look(@"of-a", @"of-b", ^{
            [WKWebsiteDataStore removeDataStoreForIdentifier:a completionHandler:^(NSError *error) {
                [WKWebsiteDataStore fetchAllDataStoreIdentifiers:^(NSArray *all) {
                    say(@"one store removed", !error && ![all containsObject:a] && [all containsObject:b], error.localizedDescription);
                    [WKWebsiteDataStore removeDataStoreForIdentifier:b completionHandler:^(NSError *e) { say(@"other store removed", !e, e.localizedDescription); }];
                }];
            }];
        }); });
        return;
    }
    NSHTTPCookie *(^cookie)(NSString *) = ^(NSString *value) {
        return [NSHTTPCookie cookieWithProperties:@{NSHTTPCookieName: @"encore", NSHTTPCookieValue: value, NSHTTPCookieDomain: @"example.com", NSHTTPCookiePath: @"/", NSHTTPCookieExpires: [NSDate dateWithTimeIntervalSinceNow:86400]}];
    };
    [own.httpCookieStore setCookie:[NSHTTPCookie cookieWithProperties:@{NSHTTPCookieName: @"control", NSHTTPCookieValue: @"1", NSHTTPCookieDomain: @"example.com", NSHTTPCookiePath: @"/", NSHTTPCookieExpires: [NSDate dateWithTimeIntervalSinceNow:86400]}] completionHandler:^{}];
    [one.httpCookieStore setCookie:cookie(@"of-a") completionHandler:^{ [two.httpCookieStore setCookie:cookie(@"of-b") completionHandler:^{
        // The cookies reach the disk a moment later.
        look(@"of-a", @"of-b", ^{ waiting++; dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 6 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ say(@"stores had time to write", YES, nil); }); });
    }]; }];
}

// ---- a collection view in a window whose layout asks for the data source while it is being made (issue 5)
@interface Layout : UICollectionViewFlowLayout @property (copy) void (^ask)(void); @end
@implementation Layout
- (void)invalidateLayoutWithContext:(UICollectionViewLayoutInvalidationContext *)c { if (self.ask) self.ask(); [super invalidateLayoutWithContext:c]; }
@end
@interface Lists : NSObject @property UICollectionView *view; @property id source; @property int made; @end
@implementation Lists
- (id)lazy {
    if (!_source) {
        if (++_made > 40) return nil;
        id source = [[UICollectionViewDiffableDataSource alloc] initWithCollectionView:_view cellProvider:^UICollectionViewCell *(UICollectionView *v, NSIndexPath *p, id item) {
            return [v dequeueReusableCellWithReuseIdentifier:@"c" forIndexPath:p]; }];
        _source = source;
    }
    return _source;
}
@end
static void lists(UIWindow *window) {
    waiting++;
    static Lists *l; l = [Lists new]; Layout *layout = [Layout new];
    l.view = [[UICollectionView alloc] initWithFrame:CGRectMake(0, 100, 300, 300) collectionViewLayout:layout];
    [l.view registerClass:UICollectionViewCell.class forCellWithReuseIdentifier:@"c"];
    [window.rootViewController.view addSubview:l.view];
    __weak Lists *weak = l; layout.ask = ^{ (void)[weak lazy]; };
    UICollectionViewDiffableDataSource *source = [l lazy];
    NSDiffableDataSourceSnapshot *snapshot = [NSDiffableDataSourceSnapshot new];
    [snapshot appendSectionsWithIdentifiers:@[@0]]; [snapshot appendItemsWithIdentifiers:@[@1, @2, @3]];
    [source applySnapshot:snapshot animatingDifferences:NO];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC), dispatch_get_main_queue(), ^{
        say(@"list in a window", l.view.window && l.made <= 2 && l.view.dataSource == l.source && l.view.visibleCells.count == 3,
            [NSString stringWithFormat:@"%d data sources, %lu cells", l.made, (unsigned long)l.view.visibleCells.count]);
    });
}

// ---- requests that would end the app on iOS 16: this bundle has no purpose strings
static void permissions(void) {
    for (NSString *f in @[@"EventKit", @"HealthKit", @"AVFAudio", @"AVFoundation"]) dlopen([NSString stringWithFormat:@"/System/Library/Frameworks/%@.framework/%@", f, f].UTF8String, RTLD_NOW);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC), dispatch_get_main_queue(), ^{
        id events = [CLS("EKEventStore") new];
        for (NSString *s in @[@"requestFullAccessToEventsWithCompletion:", @"requestWriteOnlyAccessToEventsWithCompletion:", @"requestFullAccessToRemindersWithCompletion:"])
            SEND(void (*)(id, SEL, id), events, s.UTF8String, ^(BOOL granted, NSError *e) { say(s, !granted, nil); });
        id health = [CLS("HKHealthStore") new];
        SEND(void (*)(id, SEL, id, id, id), health, "requestAuthorizationToShareTypes:readTypes:completion:", nil, NSSet.set, ^(BOOL done, NSError *e) { say(@"empty health request", done && !e, e.localizedDescription); });
        SEND(void (*)(id, SEL, id), CLS("AVSpeechSynthesizer"), "requestPersonalVoiceAuthorizationWithCompletionHandler:", ^(NSUInteger status) { say(@"personal voice", status == 2, nil); });
        Class audio = CLS("AVAudioApplication");
        if (!audio) say(@"microphone", NO, @"no AVAudioApplication");
        else SEND(void (*)(id, SEL, id), audio, "requestRecordPermissionWithCompletionHandler:", ^(BOOL granted) { say(@"microphone", !granted, nil); });
    });
    waiting += 6;
}
static void symbols(void) {
    waiting += 2;
    UIImageView *view = [UIImageView new]; UIImage *image = [UIImage systemImageNamed:@"star"];
    SEND(void (*)(id, SEL, id, id), view, "setSymbolImage:withContentTransition:", image, nil);
    say(@"symbol image", view.image == image, nil);
    SEND(void (*)(id, SEL, id, id, BOOL, id), view, "addSymbolEffect:options:animated:completion:", nil, nil, YES, ^(id context) { say(@"symbol effect ends", context != nil, nil); });
}

@interface App : UIResponder <UIApplicationDelegate> @property (strong) UIWindow *window; @end
@implementation App
- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)options {
    self.window = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds]; self.window.rootViewController = [UIViewController new];
    self.window.rootViewController.view.backgroundColor = UIColor.whiteColor; [self.window makeKeyAndVisible];
    const BOOL second = [NSFileManager.defaultManager fileExistsAtPath:[kOut stringByAppendingString:@".second"]];
    waiting = 1;
    stores(second);
    if (!second) { lists(self.window); permissions(); symbols(); }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC / 2), dispatch_get_main_queue(), ^{ say(@"started", YES, second ? @"again" : @"first"); });
    return YES;
}
@end
int main(int argc, char **argv) {
    if (!dlopen("/usr/lib/EncoreApps16.dylib", RTLD_NOW)) { fprintf(stderr, "%s\n", dlerror()); return 1; }
    @autoreleasepool { return UIApplicationMain(argc, argv, nil, @"App"); }
}
