#import <WebKit/WebKit.h>

/* Decode the contents of a file. Returns nil if the encoding is unknown. */
NSString *markdown_from_data(NSData *data, NSError **error);

/* Shows one Markdown document, styled by the user defaults in Settings.h. */
@interface MarkdownView : WKWebView

/* called each time a document is on the page */
@property (copy) void (^onRender)(void);

/* Relative links and images resolve against fileURL. */
- (void)showMarkdown:(NSString *)markdown fileURL:(NSURL *)fileURL;

/* Scrolls to the element with this id, or to the top if it is empty. */
- (void)showAnchor:(NSString *)name;

/* Takes what the find bar showed off the page. */
- (void)hideFindMatches;

/* One page as long as the document, once its images have loaded. */
- (void)createPDF:(void (^)(NSData *pdf, NSError *error))done;

/* The page as one file to share, with its styles and local images inside. */
- (void)createHTML:(NSString *)title then:(void (^)(NSString *html))done;

@end
