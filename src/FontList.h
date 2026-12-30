#import <Cocoa/Cocoa.h>

/* Editor for ordered font family fallback lists in NSUserDefaults. */
@interface FontList : NSStackView

- (instancetype)initWithDefaultsKey:(NSString *)key width:(CGFloat)width;

@end
