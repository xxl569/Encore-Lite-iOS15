// clang -fobjc-arc -framework Foundation tests/webkit/NamedStores.m -o /tmp/stores && /tmp/stores
#import <Foundation/Foundation.h>
#import <objc/runtime.h>

@interface FakeStore : NSObject
@property BOOL cleared;
@end
@implementation FakeStore
+ (id)defaultDataStore { static id store; return store ?: (store = [self new]); }
+ (id)nonPersistentDataStore { return [self new]; }
+ (NSSet *)allWebsiteDataTypes { return [NSSet setWithObject:@"cookies"]; }
- (void)removeDataOfTypes:(NSSet *)types modifiedSince:(NSDate *)date completionHandler:(void (^)(void))done {
    assert([types containsObject:@"cookies"] && [date isEqual:NSDate.distantPast]);
    dispatch_async(dispatch_get_main_queue(), ^{ self.cleared = YES; done(); });
}
@end
@interface FakeStore (Named)
@property (readonly) NSUUID *identifier;
+ (instancetype)dataStoreForIdentifier:(NSUUID *)identifier;
+ (void)fetchAllDataStoreIdentifiers:(void (^)(NSArray *))done;
+ (void)removeDataStoreForIdentifier:(NSUUID *)identifier completionHandler:(void (^)(NSError *))done;
@end

// Prevent process-wide forwarding. Only the fake store is registered.
@interface EncoreAppZeroResponder : NSObject @end
@implementation EncoreAppZeroResponder @end
static Class lookup(const char *name) {
    return !strcmp(name, "WKWebsiteDataStore") ? FakeStore.class : objc_getClass(name);
}
#define objc_getClass lookup
#import "../../shims/mobile/AppSelectorGaps.m"
#undef objc_getClass

int main(void) {
    @autoreleasepool {
        installWebKit();
        NSUUID *a = NSUUID.UUID, *b = NSUUID.UUID;
        FakeStore *one = [FakeStore dataStoreForIdentifier:a], *two = [FakeStore dataStoreForIdentifier:b];
        FakeStore *shared = FakeStore.defaultDataStore;
        assert(one && two && one != two && one != shared && two != shared);
        assert([one.identifier isEqual:a] && [two.identifier isEqual:b] && !shared.identifier);
        assert([FakeStore dataStoreForIdentifier:a] == one);
        [FakeStore fetchAllDataStoreIdentifiers:nil];
        [FakeStore fetchAllDataStoreIdentifiers:^(NSArray *ids) {
            assert(ids.count == 2 && [ids containsObject:a] && [ids containsObject:b]);
            [FakeStore removeDataStoreForIdentifier:a completionHandler:^(NSError *error) {
                assert(!error && one.cleared && !two.cleared && !shared.cleared);
                [FakeStore fetchAllDataStoreIdentifiers:^(NSArray *remaining) {
                    assert([remaining isEqual:@[b]]);
                    assert([FakeStore dataStoreForIdentifier:a] != one);
                    assert([FakeStore dataStoreForIdentifier:b] == two);
                    [FakeStore removeDataStoreForIdentifier:NSUUID.UUID completionHandler:nil];
                    dispatch_async(dispatch_get_main_queue(), ^{ puts("Named store tests passed"); exit(0); });
                }];
            }];
            assert(!one.cleared);
        }];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 3 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ exit(1); });
    }
    dispatch_main();
}
