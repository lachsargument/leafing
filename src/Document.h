#import <Cocoa/Cocoa.h>

/* A read-only Markdown file that follows changes made by other programs. */
@interface Document : NSDocument

/* Open a file in its own window, or bring that window to the front. */
+ (void)openFile:(NSURL *)url;

/* Export without asking where. */
- (void)writePDFToURL:(NSURL *)url;
- (void)writeHTMLToURL:(NSURL *)url;

@end
