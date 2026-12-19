#import <WebKit/WebKit.h>

/* Shows one Markdown document, styled by the user defaults in Settings.h. */
@interface MarkdownView : WKWebView

/* Relative links and images resolve against fileURL. */
- (void)showMarkdown:(NSString *)markdown fileURL:(NSURL *)fileURL;

@end
