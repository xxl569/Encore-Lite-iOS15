// WKWebsiteDataStore for a name (iOS 17): apps with several profiles keep the cookies and files of each apart. iOS 16 can store them wherever a
// private configuration says, so each gets a folder where iOS 17 has it, and is there again after a relaunch. If that configuration is
// missing they last until the app ends. The app's default store is never used for them, nor cleared. Begun in pull request 75.
#pragma once
#import <Foundation/Foundation.h>
#import <objc/message.h>
#import <objc/runtime.h>

static NSURL *namedStoresFolder(void) {
    NSURL *library = [NSFileManager.defaultManager URLsForDirectory:NSLibraryDirectory inDomains:NSUserDomainMask].firstObject;
    return [library URLByAppendingPathComponent:@"WebKit/WebsiteDataStore" isDirectory:YES];
}
static NSURL *namedStoreFolder(NSUUID *identifier) {
    return [namedStoresFolder() URLByAppendingPathComponent:identifier.UUIDString.lowercaseString isDirectory:YES];
}

static id newNamedStore(Class cls, NSUUID *identifier) {
    Class settings = objc_getClass("_WKWebsiteDataStoreConfiguration");
    SEL make = sel_registerName("_initWithConfiguration:");
    // What has no setter would be shared with the default store: then rather nothing is kept.
    static const char *const needed[][2] = {
        {"_setCookieStorageFile:", "Cookies/Cookies.binarycookies"}, {"_setWebStorageDirectory:", "LocalStorage"},
        {"_setIndexedDBDatabaseDirectory:", "IndexedDB"}, {"_setCacheStorageDirectory:", "CacheStorage"},
        {"_setServiceWorkerRegistrationDirectory:", "ServiceWorkers"}, {"_setResourceLoadStatisticsDirectory:", "ResourceLoadStatistics"},
        {"setNetworkCacheDirectory:", "NetworkCache"}, {"setGeneralStorageDirectory:", "Default"},
    };
    static const char *const others[][2] = {
        {"_setWebSQLDatabaseDirectory:", "WebSQL"}, {"setAlternativeServicesStorageDirectory:", "AlternativeServices"},
        {"setDeviceIdHashSaltsStorageDirectory:", "DeviceIdHashSalts"}, {"setHSTSStorageDirectory:", "HSTS"},
        {"setMediaCacheDirectory:", "MediaCache"}, {"setMediaKeysStorageDirectory:", "MediaKeys"},
    };
    BOOL whole = settings && [cls instancesRespondToSelector:make];
    for (size_t i = 0; i < sizeof needed / sizeof *needed; i++) whole = whole && [settings instancesRespondToSelector:sel_registerName(needed[i][0])];
    if (!identifier || !whole) return ((id (*)(id, SEL))objc_msgSend)(cls, sel_registerName("nonPersistentDataStore"));
    id configuration = [settings new]; NSURL *folder = namedStoreFolder(identifier);
    void (^set)(const char *const *) = ^(const char *const *pair) {
        SEL setter = sel_registerName(pair[0]);
        if ([configuration respondsToSelector:setter])
            ((void (*)(id, SEL, id))objc_msgSend)(configuration, setter, [folder URLByAppendingPathComponent:@(pair[1]) isDirectory:!strstr(pair[1], ".binarycookies")]);
    };
    for (size_t i = 0; i < sizeof needed / sizeof *needed; i++) set(needed[i]);
    for (size_t i = 0; i < sizeof others / sizeof *others; i++) set(others[i]);
    // Asking for it is enough for iOS 17 to list a store.
    [NSFileManager.defaultManager createDirectoryAtURL:[folder URLByAppendingPathComponent:@"Cookies" isDirectory:YES] withIntermediateDirectories:YES attributes:nil error:nil];
    return ((id (*)(id, SEL, id))objc_msgSend)([cls alloc], make, configuration);
}

static void installWebKit(void) {
    Class store = objc_getClass("WKWebsiteDataStore");
    if (!store || class_getClassMethod(store, sel_registerName("dataStoreForIdentifier:"))) return;
    // One object for each name: two of them would write to the same files.
    static NSMutableDictionary<NSUUID *, id> *stores;
    static char identifierKey;
    stores = [NSMutableDictionary dictionary];
    add("WKWebsiteDataStore", "dataStoreForIdentifier:", ^id(id cls, NSUUID *identifier) {
        @synchronized (stores) {
            id profile = identifier ? stores[identifier] : nil;
            if (profile) return profile;
            profile = newNamedStore(cls, identifier);
            if (identifier && profile) {
                objc_setAssociatedObject(profile, &identifierKey, identifier, OBJC_ASSOCIATION_COPY_NONATOMIC);
                stores[identifier] = profile;
            }
            return profile;
        }
    }, "@@:@", YES);
    add("WKWebsiteDataStore", "identifier", ^id(id self) { return objc_getAssociatedObject(self, &identifierKey); }, "@@:", NO);
    add("WKWebsiteDataStore", "fetchAllDataStoreIdentifiers:", ^(id cls, void (^done)(NSArray *)) {
        if (!done) return;
        NSMutableSet *all = [NSMutableSet set];
        @synchronized (stores) { [all addObjectsFromArray:stores.allKeys]; }
        for (NSString *name in [NSFileManager.defaultManager contentsOfDirectoryAtPath:namedStoresFolder().path error:nil]) {
            NSUUID *identifier = [[NSUUID alloc] initWithUUIDString:name];
            if (identifier) [all addObject:identifier];
        }
        dispatch_async(dispatch_get_main_queue(), ^{ done(all.allObjects); });
    }, "v@:@?", YES);
    add("WKWebsiteDataStore", "removeDataStoreForIdentifier:completionHandler:", ^(id cls, NSUUID *identifier, void (^done)(NSError *)) {
        dispatch_async(dispatch_get_main_queue(), ^{
            id profile = nil;
            if (identifier) @synchronized (stores) { profile = stores[identifier]; [stores removeObjectForKey:identifier]; }
            void (^finish)(void) = ^{
                NSError *error = nil; NSURL *folder = identifier ? namedStoreFolder(identifier) : nil;
                if (folder && [folder checkResourceIsReachableAndReturnError:nil]) [NSFileManager.defaultManager removeItemAtURL:folder error:&error];
                if (done) done(error);
            };
            if (!profile) { finish(); return; }
            // One that is in use is emptied first: its cookies are in the memory of another process.
            id types = ((id (*)(id, SEL))objc_msgSend)(cls, sel_registerName("allWebsiteDataTypes"));
            ((void (*)(id, SEL, id, id, id))objc_msgSend)(profile, sel_registerName("removeDataOfTypes:modifiedSince:completionHandler:"),
                                                          types, NSDate.distantPast, finish);
        });
    }, "v@:@@?", YES);
}

