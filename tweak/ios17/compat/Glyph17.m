// NSAdaptiveImageGlyph (iOS 18), a picture inside a text. iOS 17 draws none: the object keeps what it was given.
#import <UIKit/UIKit.h>

__attribute__((objc_runtime_name("NSAdaptiveImageGlyph"))) @interface EncoreAdaptiveGlyph : NSObject <NSSecureCoding, NSCopying>
@property (nonatomic, readonly, copy) NSData *imageContent;
@property (nonatomic, readonly, copy) NSString *contentIdentifier, *contentDescription;
@end
@implementation EncoreAdaptiveGlyph
- (instancetype)initWithImageContent:(NSData *)content {
    if ((self = [super init])) { _imageContent = [content copy] ?: NSData.data; _contentIdentifier = NSUUID.UUID.UUIDString; _contentDescription = @""; }
    return self;
}
- (instancetype)initWithCoder:(NSCoder *)coder {
    if ((self = [self initWithImageContent:[coder decodeObjectOfClass:NSData.class forKey:@"imageContent"]])) {
        _contentIdentifier = [coder decodeObjectOfClass:NSString.class forKey:@"contentIdentifier"] ?: _contentIdentifier;
        _contentDescription = [coder decodeObjectOfClass:NSString.class forKey:@"contentDescription"] ?: @"";
    }
    return self;
}
- (void)encodeWithCoder:(NSCoder *)coder {
    [coder encodeObject:_imageContent forKey:@"imageContent"];
    [coder encodeObject:_contentIdentifier forKey:@"contentIdentifier"];
    [coder encodeObject:_contentDescription forKey:@"contentDescription"];
}
+ (BOOL)supportsSecureCoding { return YES; }
- (id)copyWithZone:(NSZone *)zone { return self; }
+ (id)contentType { return [NSClassFromString(@"UTType") performSelector:@selector(typeWithIdentifier:) withObject:@"public.heics"]; }
- (NSUInteger)hash { return _contentIdentifier.hash; }
- (BOOL)isEqual:(id)other { return other == self || ([other isKindOfClass:EncoreAdaptiveGlyph.class] && [_imageContent isEqual:[other imageContent]]); }
@end
