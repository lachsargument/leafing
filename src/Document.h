#import <Cocoa/Cocoa.h>

/* Read-only Markdown document that reloads on external edits. */
@interface Document : NSDocument

/*
 * Open a file in its own window, or bring that window to the front. Anchor
 * is the id of an element to scroll to, or nil.
 */
+ (void)openFile:(NSURL *)url anchor:(NSString *)anchor;

/* Export directly without presenting a save panel. */
- (void)writePDFToURL:(NSURL *)url;
- (void)writeHTMLToURL:(NSURL *)url;

@end
