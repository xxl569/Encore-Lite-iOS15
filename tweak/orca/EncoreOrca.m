// Match the asset bytes already approved by Orca's own scheme handler.
// No filesystem reads or networking in the plug-in.
#import <Foundation/Foundation.h>
#import <WebKit/WebKit.h>
#include <CommonCrypto/CommonDigest.h>
#include <mach-o/dyld.h>
#include <objc/runtime.h>
#include "../../shims/common/ApplicationPath.h"

typedef struct { size_t offset, length; const char *insert; } Edit;
typedef struct { const char *path, *hash; size_t size; const Edit *edits; size_t count; } Recipe;
#include "OrcaWebKit163.h"

static const Recipe *recipeFor(NSString *path) {
    if (!path.length) return NULL;
    for (size_t i = 0; i < sizeof recipes / sizeof *recipes; ++i)
        if ([path isEqual:@(recipes[i].path)]) return &recipes[i];
    return NULL;
}

static NSData *translated(NSData *data, const Recipe *r) {
    if (!r || data.length != r->size || data.length > 10 * 1024 * 1024) return data;
    unsigned char digest[CC_SHA256_DIGEST_LENGTH];
    CC_SHA256(data.bytes, (CC_LONG)data.length, digest);
    char hex[2 * sizeof digest + 1];
    for (size_t i = 0; i < sizeof digest; ++i) snprintf(hex + 2*i, 3, "%02x", digest[i]);
    if (strcmp(r->hash, hex)) return data;
    NSMutableData *result = [NSMutableData dataWithCapacity:data.length + sizeof prefix];
    [result appendBytes:prefix length:sizeof prefix - 1];
    const uint8_t *p = data.bytes;
    size_t pos = 0;
    for (size_t i = 0; i < r->count; ++i) {
        const Edit *e = &r->edits[i];
        if (e->offset < pos || e->offset > data.length || e->length > data.length - e->offset) return data;
        [result appendBytes:p + pos length:e->offset - pos];
        [result appendBytes:e->insert length:strlen(e->insert)];
        pos = e->offset + e->length;
    }
    [result appendBytes:p + pos length:data.length - pos];
    return result;
}

// Orca sends one response and one data block per asset. Delay the headers
// until the size is known. Streamed or unrecognized responses pass through.
@interface ELOrcaTask : NSObject <WKURLSchemeTask>
@property(nonatomic, strong) id<WKURLSchemeTask> task;
@property(nonatomic, strong) NSHTTPURLResponse *pending;
@property(nonatomic) const Recipe *recipe;
@end
@implementation ELOrcaTask
- (NSURLRequest *)request { return _task.request; }
- (void)flush {
    NSHTTPURLResponse *response = _pending;
    _pending = nil;
    if (response) [_task didReceiveResponse:response];
}
- (void)didReceiveResponse:(NSURLResponse *)response {
    [self flush];
    if ([response isKindOfClass:NSHTTPURLResponse.class] &&
        [(NSHTTPURLResponse *)response statusCode] == 200 && response.expectedContentLength == (int64_t)_recipe->size &&
        [response.URL isEqual:self.request.URL]) _pending = (NSHTTPURLResponse *)response;
    else [_task didReceiveResponse:response];
}
- (void)didReceiveData:(NSData *)data {
    if (_pending) {
        NSData *result = translated(data, _recipe);
        if (result != data) {
            NSMutableDictionary *headers = [_pending.allHeaderFields mutableCopy];
            for (NSString *field in headers.allKeys)
                if ([field caseInsensitiveCompare:@"Content-Length"] == NSOrderedSame) [headers removeObjectForKey:field];
            headers[@"Content-Length"] = @(result.length).stringValue;
            NSHTTPURLResponse *updated = [[NSHTTPURLResponse alloc] initWithURL:_pending.URL statusCode:200
                                                                   HTTPVersion:@"HTTP/1.1" headerFields:headers];
            if (updated) { _pending = updated; data = result; }
        }
        [self flush];
    }
    [_task didReceiveData:data];
}
- (void)didFinish { [self flush]; [_task didFinish]; _task = nil; }
- (void)didFailWithError:(NSError *)error { [_task didFailWithError:error]; _task = nil; }
@end

@interface ELOrcaHandler : NSObject <WKURLSchemeHandler>
@property(nonatomic, strong) id<WKURLSchemeHandler> handler;
@property(nonatomic, strong) NSMapTable *tasks;
@end
@implementation ELOrcaHandler
- (void)webView:(WKWebView *)view startURLSchemeTask:(id<WKURLSchemeTask>)task {
    NSURLRequest *request = task.request;
    const Recipe *r = [request.HTTPMethod isEqual:@"GET"] && [request.URL.scheme isEqual:@"orca-mobile-web"] &&
                      [request.URL.path hasPrefix:@"/assets/"] ? recipeFor(request.URL.path) : NULL;
    if (!r) { [_handler webView:view startURLSchemeTask:task]; return; }
    ELOrcaTask *wrapper = [ELOrcaTask new];
    wrapper.task = task;
    wrapper.recipe = r;
    [_tasks setObject:wrapper forKey:task];
    [_handler webView:view startURLSchemeTask:wrapper];
}
- (void)webView:(WKWebView *)view stopURLSchemeTask:(id<WKURLSchemeTask>)task {
    ELOrcaTask *wrapper = [_tasks objectForKey:task];
    wrapper.task = nil;
    [_tasks removeObjectForKey:task];
    [_handler webView:view stopURLSchemeTask:wrapper ?: task];
}
@end

static NSString *terminalHTML(NSString *html) {
    NSString *end = @"\n</script>\n</body>\n</html>";
    const Recipe *r = recipeFor(@"terminal");
    if (!r || ![html hasSuffix:end] || ![html containsString:@"window.__orcaTerminalTextScale = "]) return html;
    NSData *bytes = [html dataUsingEncoding:NSUTF8StringEncoding];
    if (bytes.length < r->size + end.length) return html;
    NSRange range = NSMakeRange(bytes.length - end.length - r->size, r->size);
    NSData *script = [bytes subdataWithRange:range], *result = translated(script, r);
    if (result == script) return html;
    NSMutableData *page = [bytes mutableCopy];
    [page replaceBytesInRange:range withBytes:result.bytes length:result.length];
    return [[NSString alloc] initWithData:page encoding:NSUTF8StringEncoding] ?: html;
}

__attribute__((constructor))
static void startOrca(void) {
    char path[4096];
    uint32_t size = sizeof path;
    if (_NSGetExecutablePath(path, &size) || !encore_application_path(path)) return;
    @autoreleasepool {
        NSOperatingSystemVersion host = NSProcessInfo.processInfo.operatingSystemVersion;
        if (host.majorVersion != 16 || host.minorVersion >= 4 ||
            ![NSBundle.mainBundle.bundleIdentifier isEqual:@"com.stably.orca.mobile"]) return;
        SEL set = @selector(setURLSchemeHandler:forURLScheme:);
        Method method = class_getInstanceMethod(WKWebViewConfiguration.class, set);
        if (method) {
            IMP original = method_getImplementation(method);
            method_setImplementation(method, imp_implementationWithBlock(^(id obj, id handler, NSString *scheme) {
                if (handler && [scheme isEqual:@"orca-mobile-web"] && ![handler isKindOfClass:ELOrcaHandler.class]) {
                    ELOrcaHandler *proxy = [ELOrcaHandler new];
                    proxy.handler = handler;
                    proxy.tasks = [NSMapTable weakToWeakObjectsMapTable];
                    handler = proxy;
                }
                ((void (*)(id, SEL, id, id))original)(obj, set, handler, scheme);
            }));
        }
        SEL load = @selector(loadHTMLString:baseURL:);
        Method html = class_getInstanceMethod(WKWebView.class, load);
        if (html) {
            IMP original = method_getImplementation(html);
            method_setImplementation(html, imp_implementationWithBlock(^id(id obj, NSString *page, NSURL *url) {
                return ((id (*)(id, SEL, id, id))original)(obj, load, terminalHTML(page), url);
            }));
        }
    }
}
