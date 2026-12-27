#import "MarkdownView.h"

/* Shows the system find bar, the one TextEdit uses, above a web view. */
@interface FindContainer : NSView <NSTextFinderBarContainer>

@property (readonly) NSTextFinder *finder;

- (instancetype)initWithWebView:(MarkdownView *)webView;

@end
