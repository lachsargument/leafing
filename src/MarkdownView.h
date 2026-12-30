#import <WebKit/WebKit.h>

/* Decode the contents of a file. Returns nil if the encoding is unknown. */
NSString *markdown_from_data(NSData *data, NSError **error);

/* Shows one Markdown document, styled by the user defaults in Settings.h. */
@interface MarkdownView : WKWebView

/* Invoked after each document render completes. */
@property (copy) void (^onRender)(void);

/* Relative links and images resolve against fileURL. */
- (void)showMarkdown:(NSString *)markdown fileURL:(NSURL *)fileURL;

/* Scrolls to the element with this id, or to the top if it is empty. */
- (void)showAnchor:(NSString *)name;

/* Clear active find highlights. */
- (void)hideFindMatches;

/* Render single-page PDF once images load. */
- (void)createPDF:(void (^)(NSData *pdf, NSError *error))done;

/* Export standalone HTML with inlined styles and local images. */
- (void)createHTML:(NSString *)title then:(void (^)(NSString *html))done;

@end
