#import <Cocoa/Cocoa.h>

/* A square icon that gets a gray fill below the pointer, as in Xcode. */
NSButton *icon_button(NSString *symbol, NSString *title, id target, SEL action);

/*
 * A floating list of the open documents, to bring them to the front, show
 * them in Finder or close them. It follows which document is in front.
 */
@interface WindowListPanel : NSPanel

- (void)toggle;

/* Show the current state. Document is nil if none is in front. */
- (void)updateForDocument:(NSDocument *)document;

@end
