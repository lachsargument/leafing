#import "FindContainer.h"

@implementation FindContainer {
	MarkdownView *_webView;
}

@synthesize findBarView = _findBarView;
@synthesize findBarVisible = _findBarVisible;

- (instancetype)initWithWebView:(MarkdownView *)webView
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
	/* The page dims itself, as in Safari. */
	_finder.incrementalSearchingShouldDimContentView = NO;
	[NSNotificationCenter.defaultCenter
		addObserver:self
		   selector:@selector(findTextDidChange:)
		       name:NSControlTextDidChangeNotification
		     object:nil];
	return self;
}

/* The bar does not search for nothing, which would leave the old matches. */
- (void)findTextDidChange:(NSNotification *)note
{
	NSTextField *field = note.object;

	if ([field isDescendantOf:_findBarView] && !field.stringValue.length)
		[_webView hideFindMatches];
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
	if (visible)
		return;
	/* otherwise the arrow keys would no longer scroll the document */
	[self.window makeFirstResponder:_webView];
	[_webView hideFindMatches];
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
