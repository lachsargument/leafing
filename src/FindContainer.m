#import "FindContainer.h"

@implementation FindContainer {
	WKWebView *_webView;
}

@synthesize findBarView = _findBarView;
@synthesize findBarVisible = _findBarVisible;

- (instancetype)initWithWebView:(WKWebView *)webView
{
	self = [super initWithFrame:NSZeroRect];
	if (!self)
		return nil;

	_webView = webView;
	[self addSubview:webView];

	/*
	 * WKWebView has the methods a finder needs, but WebKit's headers do
	 * not say so, hence the cast.
	 */
	_finder = [NSTextFinder new];
	_finder.client = (id<NSTextFinderClient>)webView;
	_finder.findBarContainer = self;
	_finder.incrementalSearchingEnabled = YES;
	_finder.incrementalSearchingShouldDimContentView = YES;
	return self;
}

- (void)setFindBarView:(NSView *)view
{
	[_findBarView removeFromSuperview];
	_findBarView = view;
	[self showFindBarView];
}

- (void)setFindBarVisible:(BOOL)visible
{
	_findBarVisible = visible;
	[self showFindBarView];
	/* otherwise the arrow keys would no longer scroll the document */
	if (!visible)
		[self.window makeFirstResponder:_webView];
}

- (void)showFindBarView
{
	if (_findBarVisible && _findBarView)
		[self addSubview:_findBarView];
	else
		[_findBarView removeFromSuperview];
	self.needsLayout = YES;
}

- (void)findBarViewDidChangeHeight
{
	self.needsLayout = YES;
}

/*
 * Frames are set by hand because the system's bar does not support
 * constraints: in a stack view, AppKit throws when the bar closes.
 */
- (void)layout
{
	NSRect bar, page;
	BOOL shown = _findBarView.superview == self;

	[super layout];
	NSDivideRect(self.bounds, &bar, &page,
		     shown ? NSHeight(_findBarView.frame) : 0, NSMaxYEdge);
	if (shown)
		_findBarView.frame = bar;
	_webView.frame = page;
}

- (NSView *)contentView
{
	return _webView;
}

@end
