#import <Cocoa/Cocoa.h>

/*
 * Edits a user default that holds font families in order of preference, where
 * each font fills in for characters the ones before it lack. The families are
 * tokens in a text field, which completes typed names, and a menu adds more.
 */
@interface FontList : NSStackView

- (instancetype)initWithDefaultsKey:(NSString *)key width:(CGFloat)width;

@end
