#import <Cocoa/Cocoa.h>

/* A square icon that gets a gray fill below the pointer, as in Xcode. */
NSButton *icon_button(NSString *symbol, NSString *title, id target, SEL action);

/* A floating window that follows which document is in front. */
@interface SidePanel : NSPanel

- (void)toggle;

/* For subclasses: show the current state. Document is nil if none is in front. */
- (void)updateForDocument:(NSDocument *)document;

@end

/* Lists the open documents, to bring them to the front or close them. */
@interface WindowListPanel : SidePanel
@end

/*
 * Shows the folder of the front document. Other files in the same tree keep
 * the root in place. The menu on top goes to a folder further up, and a double
 * click to one further down. The filter searches all folders below the root.
 */
@interface FileTreePanel : SidePanel
@end
