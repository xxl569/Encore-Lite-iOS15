// CoreML, PassKit and Network additions of iOS 17/18. Foundation only, so none of those frameworks is linked.
#import <Foundation/Foundation.h>
#import <objc/runtime.h>

#define RUNTIME(name) __attribute__((objc_runtime_name(#name), visibility("default")))
#define EXPORT __attribute__((visibility("default"), used))

// CoreML. MLAllComputeDevices() (Constants.m) lists none, so instances only come from the app itself.
RUNTIME(MLNeuralEngineComputeDevice)
@interface EncoreNeuralEngineDevice : NSObject
@end
@implementation EncoreNeuralEngineDevice
- (NSInteger)totalNeuralEngineCoreCount { return 0; }
@end

// PassKit identity verification: the descriptor can be built, but iOS 16 cannot request this document.
RUNTIME(PKIdentityNationalIDCardDescriptor)
@interface EncoreNationalIDDescriptor : NSObject {
    NSMutableArray *_elements;
    NSMapTable *_intents;
}
@property (nonatomic, copy) NSString *regionCode;
@end
@implementation EncoreNationalIDDescriptor
- (instancetype)init {
    if ((self = [super init])) {
        _elements = [NSMutableArray array];
        _intents = [NSMapTable strongToStrongObjectsMapTable];
    }
    return self;
}
- (NSArray *)elements { return [_elements copy]; }
- (void)addElements:(NSArray *)elements withIntentToStore:(id)intent {
    for (id element in elements) {
        [_elements addObject:element];
        if (intent) [_intents setObject:intent forKey:element];
    }
}
- (id)intentToStoreForElement:(id)element { return [_intents objectForKey:element]; }
@end

// Network proxy configurations (iOS 17). URLSession on iOS 16 takes SOCKS and HTTP proxies from a dictionary, so those work there, as
// in ../frameworks/Proxies.swift for Swift. Nothing else on iOS 16 accepts one (no WKWebsiteDataStore.proxyConfigurations).
extern const char *nw_endpoint_get_hostname(id endpoint);
extern uint16_t nw_endpoint_get_port(id endpoint);
@interface EncoreProxyConfig : NSObject
@property (nonatomic, strong) id endpoint, tlsOptions;
@property (nonatomic) BOOL socks, failover;
@property (nonatomic, copy) NSString *user, *password;
@property (nonatomic, strong) NSMutableArray<NSString *> *matchDomains, *excludedDomains;
@end
@implementation EncoreProxyConfig
- (NSDictionary *)dictionary {
    const char *name = _endpoint ? nw_endpoint_get_hostname(_endpoint) : NULL;
    NSString *host = name ? @(name) : nil; NSNumber *port = _endpoint ? @(nw_endpoint_get_port(_endpoint)) : @0;
    if (!host.length || !port.intValue) return nil;
    NSMutableDictionary *made = [NSMutableDictionary dictionary];
    if (_socks) {
        [made addEntriesFromDictionary:@{@"SOCKSEnable": @1, @"SOCKSProxy": host, @"SOCKSPort": port, @"kCFStreamPropertySOCKSVersion": @"kCFStreamSocketSOCKSVersion5"}];
        if (_user) { made[@"SOCKSUser"] = _user; made[@"kCFStreamPropertySOCKSUser"] = _user; }
        if (_password) made[@"kCFStreamPropertySOCKSPassword"] = _password;
    } else {
        [made addEntriesFromDictionary:@{@"HTTPEnable": @1, @"HTTPProxy": host, @"HTTPPort": port, @"HTTPSEnable": @1, @"HTTPSProxy": host, @"HTTPSPort": port}];
        if (_user) made[@"kCFProxyUsernameKey"] = _user;
        if (_password) made[@"kCFProxyPasswordKey"] = _password;
    }
    if (_excludedDomains.count) {
        NSMutableArray *all = [NSMutableArray array];
        for (NSString *domain in _excludedDomains) { [all addObject:domain]; [all addObject:[@"*." stringByAppendingString:domain]]; }
        made[@"ExceptionsList"] = all;
    }
    return made;
}
@end

static EncoreProxyConfig *proxy(id endpoint, BOOL socks) {
    EncoreProxyConfig *config = [EncoreProxyConfig new];
    config.endpoint = endpoint;
    config.socks = socks;
    config.matchDomains = [NSMutableArray array];
    config.excludedDomains = [NSMutableArray array];
    return config;
}
EXPORT __attribute__((ns_returns_retained)) id nw_proxy_config_create_http_connect(id endpoint, id tlsOptions) {
    EncoreProxyConfig *config = proxy(endpoint, NO);
    config.tlsOptions = tlsOptions;
    return config;
}
// Surge ends without these two as it fetches a website's icon (issue 85).
EXPORT __attribute__((ns_returns_retained)) id nw_proxy_config_create_socksv5(id endpoint) { return proxy(endpoint, YES); }
EXPORT void nw_proxy_config_set_failover_allowed(id config, bool allowed) {
    if ([config isKindOfClass:EncoreProxyConfig.class]) ((EncoreProxyConfig *)config).failover = allowed;
}
EXPORT bool nw_proxy_config_get_failover_allowed(id config) { return [config isKindOfClass:EncoreProxyConfig.class] && ((EncoreProxyConfig *)config).failover; }
EXPORT void nw_proxy_config_set_username_and_password(id config, const char *user, const char *password) {
    if (![config isKindOfClass:EncoreProxyConfig.class]) return;
    ((EncoreProxyConfig *)config).user = user ? @(user) : nil;
    ((EncoreProxyConfig *)config).password = password ? @(password) : nil;
}

// NSURLSessionConfiguration.proxyConfigurations. Without it the session would go on without the proxy the app chose, and say nothing.
__attribute__((constructor)) static void sessionProxies(void) {
    static const char key;
    Class cls = NSURLSessionConfiguration.class; SEL set = sel_registerName("setProxyConfigurations:"), get = sel_registerName("proxyConfigurations");
    if (class_getInstanceMethod(cls, set)) return;
    class_addMethod(cls, get, imp_implementationWithBlock(^NSArray *(id self) { return objc_getAssociatedObject(self, &key) ?: @[]; }), "@@:");
    class_addMethod(cls, set, imp_implementationWithBlock(^(NSURLSessionConfiguration *self, NSArray *configurations) {
        objc_setAssociatedObject(self, &key, configurations, OBJC_ASSOCIATION_COPY_NONATOMIC);
        if (!configurations.count) self.connectionProxyDictionary = nil;
        for (id one in configurations) {
            NSDictionary *found = [one isKindOfClass:EncoreProxyConfig.class] ? [one dictionary] : nil;
            if (found) { self.connectionProxyDictionary = found; break; }
        }
    }), "v@:@");
}

static void append(id config, NSString * (^domain)(void), BOOL excluded) {
    if (![config isKindOfClass:EncoreProxyConfig.class]) return;
    NSString *value = domain();
    EncoreProxyConfig *to = config;
    if (value) [excluded ? to.excludedDomains : to.matchDomains addObject:value];
}

EXPORT void nw_proxy_config_add_match_domain(id config, const char *domain) {
    append(config, ^{ return domain ? [NSString stringWithUTF8String:domain] : nil; }, NO);
}

EXPORT void nw_proxy_config_add_excluded_domain(id config, const char *domain) {
    append(config, ^{ return domain ? [NSString stringWithUTF8String:domain] : nil; }, YES);
}
