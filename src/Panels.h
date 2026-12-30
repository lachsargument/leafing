#import <Cocoa/Cocoa.h>

/* Square SF Symbol icon button with hover highlight. */
NSButton *icon_button(NSString *symbol, NSString *title, id target, SEL action);

/* Floating panel listing open documents, tracking the active window. */
@interface WindowListPanel : NSPanel

- (void)toggle;

/* Refresh list, selecting document (nil if none is active). */
- (void)updateForDocument:(NSDocument *)document;

@end
