#import <Cocoa/Cocoa.h>

/* User defaults keys; empty font lists use stylesheet defaults. */
extern NSString *const BodyFontsKey;
extern NSString *const CodeFontsKey;
extern NSString *const FontSizeKey;
extern NSString *const MaxWidthKey;
/* see Shortcut.h for the format */
extern NSString *const WindowListShortcutKey;

@interface SettingsController : NSWindowController

+ (void)registerDefaults;

/* Adjust text size in points, clamped to valid range. */
+ (void)changeFontSizeBy:(double)points;

@end
