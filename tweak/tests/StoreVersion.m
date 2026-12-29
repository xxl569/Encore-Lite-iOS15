// clang -fobjc-arc -Wall -Werror -framework Foundation -lsqlite3 tweak/tests/StoreVersion.m -o /tmp/version && /tmp/version
// What Apple is asked for. On a Mac none of the switches' files exist: compatibility is on and decrypt.day off.
#import "../installer/EncoreInstaller.m"
#include <assert.h>
#import "../../shims/common/SystemVersion.h"

static NSDictionary *asked(NSString *url, NSDictionary *body, NSPropertyListFormat format) {
    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:url]];
    request.HTTPBody = [NSPropertyListSerialization dataWithPropertyList:body format:format options:0 error:nil];
    NSURLRequest *result = withStoreVersion(request); NSPropertyListFormat actual;
    NSDictionary *parsed = [NSPropertyListSerialization propertyListWithData:result.HTTPBody options:0 format:&actual error:nil];
    assert(actual == format);
    if (result != request) assert([result valueForHTTPHeaderField:@"Content-Length"].integerValue == (NSInteger)result.HTTPBody.length);
    return parsed;
}

int main(void) {
    @autoreleasepool {
        NSString *buy = @"https://p25-buy.itunes.apple.com/WebObjects/MZBuy.woa/wa/buyProduct";
        NSDictionary *body = @{@"osVersion": @"16.3.1", @"mtOsVersion": @"16.3.1", @"osBuildNumber": @"20D67", @"salableAdamId": @1};
        for (NSNumber *format in @[@(NSPropertyListXMLFormat_v1_0), @(NSPropertyListBinaryFormat_v1_0)]) {
            NSDictionary *sent = asked(buy, body, format.unsignedIntegerValue);
            assert([sent[@"osVersion"] isEqual:@"18.7"] && [sent[@"mtOsVersion"] isEqual:@"18.7"] && [sent[@"osBuildNumber"] isEqual:@"22H20"]);
            assert(!sent[@"mtOsBuildNumber"] && [sent[@"salableAdamId"] isEqual:@1]);
            assert([asked(@"https://example.invalid/buyProduct", body, format.unsignedIntegerValue) isEqual:body]);
        }
        assert(ELAppleIdentifier(@"com.apple.AppStoreConnect") && ELAppleIdentifier(@"COM.Apple.x") && !ELAppleIdentifier(@"com.apples.reader") && !ELAppleIdentifier(@1));
        assert(ELVersionNumber(@"16.4") > ELVersionNumber(@"16.3.1") && ELVersionNumber(@"16.3.2") > ELVersionNumber(@"16.3.1") && !ELVersionNumber(@"16.bad"));
        puts("Store version passed");
    }
}
