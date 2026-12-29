// Muse animates a new layout without changing the items (side menu: collection, Ideas: table).
// iOS 16.0 checks performBatchUpdates:completion: itself. Let UIKit mark the call as a diffable
// update and restore the previous state, just as it does for the data source's own updates.
#import <Foundation/Foundation.h>
#include <objc/runtime.h>

// The Swift data sources are not subclasses of the Objective-C ones. Collections expose the flag
// directly. On iOS 16.0 tables instead ask the data source via _UIDiffableDataSourceIdentifying.
@protocol EncoreBatchView
- (void)performBatchUpdates:(void (^)(void))updates completion:(void (^)(BOOL))completion;
- (void)_performDiffableUpdate:(void (^)(void))updates;
- (BOOL)_isConnectedToDiffableDataSource;
- (id)dataSource;
- (BOOL)_isDiffableDataSource;
@end

typedef void (*Batch)(id, SEL, void (^)(void), void (^)(BOOL));
static Batch collectionBatch, tableBatch;

static void collectionUpdates(id view, SEL cmd, void (^updates)(void), void (^completion)(BOOL)) {
    if ([view respondsToSelector:@selector(_performDiffableUpdate:)] &&
        [view respondsToSelector:@selector(_isConnectedToDiffableDataSource)] && [view _isConnectedToDiffableDataSource]) {
        [view _performDiffableUpdate:^{ collectionBatch(view, cmd, updates, completion); }];
    } else {
        collectionBatch(view, cmd, updates, completion);
    }
}

static void tableUpdates(id view, SEL cmd, void (^updates)(void), void (^completion)(BOOL)) {
    id source = [view dataSource];
    if ([view respondsToSelector:@selector(_performDiffableUpdate:)] &&
        [source respondsToSelector:@selector(_isDiffableDataSource)] && [source _isDiffableDataSource]) {
        [view _performDiffableUpdate:^{ tableBatch(view, cmd, updates, completion); }];
    } else {
        tableBatch(view, cmd, updates, completion);
    }
}

static void installBatchUpdates(Class collection, Class table, NSOperatingSystemVersion version) {
    SEL selector = @selector(performBatchUpdates:completion:);
    Method m = class_getInstanceMethod(collection, selector);
    if (m) collectionBatch = (Batch)method_setImplementation(m, (IMP)collectionUpdates);
    if (version.majorVersion == 16 && version.minorVersion == 0) {
        m = class_getInstanceMethod(table, selector);
        if (m) tableBatch = (Batch)method_setImplementation(m, (IMP)tableUpdates);
    }
}

#ifndef ENCORE_BATCH_TEST
__attribute__((constructor)) static void install(void) {
    installBatchUpdates(objc_getClass("UICollectionView"), objc_getClass("UITableView"),
                        NSProcessInfo.processInfo.operatingSystemVersion);
}
#endif
