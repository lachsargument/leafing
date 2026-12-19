#import <Cocoa/Cocoa.h>

/*
 * User defaults keys. Fonts are lists of family names in order of preference,
 * and an empty list means GitHub's default.
 */
extern NSString *const BodyFontsKey;
extern NSString *const CodeFontsKey;
extern NSString *const FontSizeKey;
extern NSString *const MaxWidthKey;
/* see Shortcut.h for the format */
extern NSString *const WindowListShortcutKey;
extern NSString *const FileTreeShortcutKey;

@interface SettingsController : NSWindowController

+ (void)registerDefaults;

/* Change the text size by points, within the supported range. */
+ (void)changeFontSizeBy:(double)points;

@end
