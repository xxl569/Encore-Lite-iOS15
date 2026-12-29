// clang -fobjc-arc -Wall -Werror -framework Foundation tests/mobile/DiffableUpdates.m -o /tmp/batch && /tmp/batch
#define ENCORE_BATCH_TEST
#import "../../shims/mobile/DiffableUpdates.m"
#include <assert.h>

@interface MockSource : NSObject
@property BOOL diffable;
@end
@implementation MockSource
- (BOOL)_isDiffableDataSource { return self.diffable; }
@end

@interface MockList : NSObject
@property int marks, calls, depth;
@property BOOL diffable;
@property id dataSource;
@end
@implementation MockList
- (void)_performDiffableUpdate:(void (^)(void))body {
    self.marks++;
    self.depth++;
    @try { body(); } @finally { self.depth--; }
}
@end

// These classes must have distinct implementations. A shared saved IMP sends one to the wrong list.
@interface MockCollection : MockList @end
@implementation MockCollection
- (BOOL)_isConnectedToDiffableDataSource { return self.diffable; }
- (void)performBatchUpdates:(void (^)(void))updates completion:(void (^)(BOOL))completion {
    assert([self isKindOfClass:MockCollection.class]);
    self.calls++;
    if (updates) updates();
    if (completion) completion(NO);
}
@end

@interface MockTable : MockList
@property BOOL noMarker;
@end
@implementation MockTable
- (BOOL)respondsToSelector:(SEL)sel {
    if (self.noMarker && sel == @selector(_performDiffableUpdate:)) return NO;
    return [super respondsToSelector:sel];
}
- (void)performBatchUpdates:(void (^)(void))updates completion:(void (^)(BOOL))completion {
    assert([self isKindOfClass:MockTable.class]);
    self.calls++;
    if (self.diffable && !self.depth) [NSException raise:NSInternalInconsistencyException format:@"unmarked"];
    if (updates) updates();
    if (completion) completion(YES);
}
@end

int main(void) {
    @autoreleasepool {
        SEL sel = @selector(performBatchUpdates:completion:);
        IMP before = [MockTable instanceMethodForSelector:sel];
        installBatchUpdates(Nil, MockTable.class, (NSOperatingSystemVersion){16, 1, 0});
        installBatchUpdates(Nil, MockTable.class, (NSOperatingSystemVersion){17, 0, 0});
        assert(before == [MockTable instanceMethodForSelector:sel]);
        MockTable *table = [MockTable new];
        MockSource *source = [MockSource new];
        table.dataSource = source;
        table.diffable = source.diffable = YES;
        @try { [table performBatchUpdates:nil completion:nil]; assert(0); }
        @catch (NSException *e) { assert([e.name isEqual:NSInternalInconsistencyException]); }
        installBatchUpdates(MockCollection.class, MockTable.class, (NSOperatingSystemVersion){16, 0, 3});
        __block int changes = 0, callbacks = 0;
        [table performBatchUpdates:^{
            assert(table.depth == 1);
            changes++;
            [table performBatchUpdates:nil completion:nil];
            assert(table.depth == 1);
        } completion:^(BOOL done) { assert(done); callbacks++; }];
        assert(table.calls == 3 && table.marks == 2 && table.depth == 0 && changes == 1 && callbacks == 1);
        @try {
            [table performBatchUpdates:^{ [NSException raise:@"UserError" format:@"propagate"]; } completion:nil];
            assert(0);
        } @catch (NSException *e) { assert([e.name isEqual:@"UserError"]); }
        assert(table.depth == 0 && table.calls == 4 && table.marks == 3);
        table.diffable = source.diffable = NO;
        [table performBatchUpdates:nil completion:nil];
        table.dataSource = [NSObject new];
        [table performBatchUpdates:nil completion:nil];
        table.dataSource = nil;
        [table performBatchUpdates:nil completion:nil];
        assert(table.marks == 3 && table.calls == 7);
        table.noMarker = YES;
        source.diffable = YES;
        table.dataSource = source;
        [table performBatchUpdates:nil completion:nil];
        assert(table.marks == 3 && table.calls == 8);
        MockCollection *collection = [MockCollection new];
        [collection performBatchUpdates:nil completion:nil];
        collection.diffable = YES;
        [collection performBatchUpdates:^{ changes++; } completion:^(BOOL done) { assert(!done); callbacks++; }];
        assert(collection.calls == 2 && collection.marks == 1 && changes == 2 && callbacks == 2);
        puts("Diffable table and collection updates passed");
    }
}
