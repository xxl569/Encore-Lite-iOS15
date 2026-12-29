// clang -fobjc-arc -framework Foundation tests/mobile/HealthAuthorization.m -o /tmp/health && /tmp/health
#import "../../shims/mobile/HealthTypes.m"

@interface FutureType : NSObject @end
@implementation FutureType @end

@interface TestHealthStore : NSObject
@property NSUInteger asks, checks;
@property NSSet *sharing, *reading;
@end
@implementation TestHealthStore
- (void)requestAuthorizationToShareTypes:(NSSet *)share readTypes:(NSSet *)read completion:(void (^)(BOOL, NSError *))done {
    self.asks++;
    self.sharing = share;
    self.reading = read;
}
- (void)getRequestStatusForAuthorizationToShareTypes:(NSSet *)share readTypes:(NSSet *)read completion:(void (^)(NSInteger, NSError *))done {
    self.checks++;
    self.sharing = share;
    self.reading = read;
}
@end

static void empty(TestHealthStore *store, NSSet *share, NSSet *read) {
    dispatch_semaphore_t asked = dispatch_semaphore_create(0), checked = dispatch_semaphore_create(0);
    [store requestAuthorizationToShareTypes:share readTypes:read completion:^(BOOL success, NSError *error) {
        assert(success && !error && !NSThread.isMainThread);
        dispatch_semaphore_signal(asked);
    }];
    [store getRequestStatusForAuthorizationToShareTypes:share readTypes:read completion:^(NSInteger status, NSError *error) {
        assert(status == 2 && !error && !NSThread.isMainThread);
        dispatch_semaphore_signal(checked);
    }];
    assert(!store.asks && !store.checks);
    assert(!dispatch_semaphore_wait(asked, dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC)));
    assert(!dispatch_semaphore_wait(checked, dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC)));
}

int main(void) {
    @autoreleasepool {
        gQuantity = FutureType.class;
        hookStore(TestHealthStore.class);
        TestHealthStore *store = [TestHealthStore new];
        id future = [FutureType new], real = [NSObject new];
        NSSet *unsupported = [NSSet setWithObject:future], *mixed = [NSSet setWithObjects:future, real, nil];
        empty(store, unsupported, nil);
        empty(store, nil, nil);
        empty(store, NSSet.set, NSSet.set);
        empty(store, nil, NSSet.set);
        [store requestAuthorizationToShareTypes:nil readTypes:nil completion:nil];
        [store getRequestStatusForAuthorizationToShareTypes:nil readTypes:nil completion:nil];
        [store requestAuthorizationToShareTypes:unsupported readTypes:mixed completion:nil];
        assert(store.asks == 1 && !store.sharing.count && [store.reading isEqual:[NSSet setWithObject:real]]);
        [store getRequestStatusForAuthorizationToShareTypes:mixed readTypes:nil completion:nil];
        assert(store.checks == 1 && [store.sharing isEqual:[NSSet setWithObject:real]] && !store.reading);
        puts("Health authorization tests passed");
    }
}
