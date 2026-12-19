#import <Cocoa/Cocoa.h>

/*
 * User defaults keys. The font name "default" means GitHub's default. It is
 * not an empty string because popup bindings treat that as no selection.
 */
extern NSString *const BodyFontKey;
extern NSString *const CodeFontKey;
extern NSString *const FontSizeKey;
extern NSString *const MaxWidthKey;

@interface SettingsController : NSWindowController

+ (void)registerDefaults;

/* Change the text size by points, within the supported range. */
+ (void)changeFontSizeBy:(double)points;

@end
