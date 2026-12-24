#import <Cocoa/Cocoa.h>

/*
 * Edits a user default that holds font families in order of preference, where
 * each font fills in for characters the ones before it lack. Each font is a
 * row with a field that searches the installed fonts as one types, but takes
 * any name.
 */
@interface FontList : NSStackView

- (instancetype)initWithDefaultsKey:(NSString *)key width:(CGFloat)width;

@end
