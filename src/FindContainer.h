#import "MarkdownView.h"

/* Hosts the system find bar above a MarkdownView. */
@interface FindContainer : NSView <NSTextFinderBarContainer>

@property (readonly) NSTextFinder *finder;

- (instancetype)initWithWebView:(MarkdownView *)webView;

@end
