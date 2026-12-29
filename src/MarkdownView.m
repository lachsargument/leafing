#import "MarkdownView.h"

#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

#import "Document.h"
#import "Settings.h"
#include "markdown.h"

/*
 * Receives what viewer.js sends. This is not the view itself because the web
 * configuration retains its handlers, which would keep the view alive.
 */
@interface PageMessages : NSObject <WKScriptMessageHandler>
@property (weak) WKWebView *view;
@end

@implementation PageMessages

- (void)userContentController:(WKUserContentController *)controller
	didReceiveScriptMessage:(WKScriptMessage *)message
{
	(void)controller;
	if ([message.name isEqualToString:@"copy"]) {
		[NSPasteboard.generalPasteboard clearContents];
		[NSPasteboard.generalPasteboard
			setString:message.body
			  forType:NSPasteboardTypeString];
		return;
	}
	/*
	 * AppKit makes the title bar opaque when a web view scrolls below it,
	 * but does not go back at the top, so do both here.
	 */
	self.view.window.titlebarAppearsTransparent = ![message.body boolValue];
}

@end

NSString *markdown_from_data(NSData *data, NSError **error)
{
	NSString *text = [[NSString alloc] initWithData:data
					       encoding:NSUTF8StringEncoding];

	/* Detection can mistake short UTF-8 text, so it is only a fallback. */
	if (!text)
		[NSString stringEncodingForData:data
				encodingOptions:nil
				convertedString:&text
			    usedLossyConversion:NULL];
	if (!text && error)
		*error = [NSError
			errorWithDomain:NSCocoaErrorDomain
				   code:NSFileReadUnknownStringEncodingError
			       userInfo:nil];
	return text;
}

/*
 * The system find bar talks to WKWebView through methods that AppKit does not
 * publish, and AppKit draws the matches in windows of its own. WebKit's side
 * of that is unfinished: matches land where they would be had the page never
 * scrolled, the page never scrolls to one, and the marks float over the find
 * bar. So the bar only counts matches here, and WebKit draws them on the page
 * with the find overlay Safari uses.
 */
@interface WKWebView (Find)
- (void)findMatchesForString:(NSString *)string
	     relativeToMatch:(id)match
		 findOptions:(NSUInteger)options
		  maxResults:(NSUInteger)max
	     resultCollector:(void (^)(NSArray *, BOOL))collect;
- (void)_findString:(NSString *)string
	    options:(NSUInteger)options
	   maxCount:(NSUInteger)max;
- (void)_hideFindUI;
@end

/* the find bar's options */
enum {
	BarBackwards = 1 << 0,
	BarIgnoreCase = 1 << 2,
	BarStartsWith = 1 << 3,
};

/* WebKit's options for its own find */
enum {
	FindIgnoreCase = 1 << 0,
	FindAtWordStarts = 1 << 1,
	FindBackwards = 1 << 3,
	FindWrapAround = 1 << 4,
	FindShowOverlay = 1 << 5,
	FindShowIndicator = 1 << 6,
};

/* WebKit marks no more matches than it counts. */
static const NSUInteger MaxMatches = 1000;

/* a match by its place in the list, as WebKit keeps the matches */
@interface FindMatch : NSObject
@property NSUInteger index;
@property (weak) NSView *containingView;
@end

@implementation FindMatch

/* WebKit draws the match, so AppKit gets nothing to draw. */
- (NSArray *)textRects
{
	return @[];
}

- (void)generateTextImage:(void (^)(NSImage *))done
{
	done(nil);
}

@end

@interface MarkdownView () <WKNavigationDelegate>
@end

@implementation MarkdownView {
	NSString *_findString;
	NSUInteger _findOptions;
	NSUInteger _matchCount;
	NSUInteger _shownMatch;
	NSString *_html;
	NSURL *_fileURL;
	NSString *_anchor;
	BOOL _loadExpected;
	BOOL _ready;
}

static NSString *bundled_text(NSString *name)
{
	NSURL *url = [NSBundle.mainBundle URLForResource:name
					   withExtension:nil];
	NSString *text = [NSString stringWithContentsOfURL:url
						  encoding:NSUTF8StringEncoding
						     error:NULL];

	NSCAssert(text, @"missing resource %@", name);
	return text;
}

/* nil if the file is missing or its type is unknown */
static NSString *data_url(NSURL *file)
{
	NSData *data = [NSData dataWithContentsOfURL:file];
	UTType *type = [UTType typeWithFilenameExtension:file.pathExtension];

	if (!data || !type.preferredMIMEType)
		return nil;
	return [NSString
		stringWithFormat:@"data:%@;base64,%@", type.preferredMIMEType,
				 [data base64EncodedStringWithOptions:0]];
}

static WKUserScript *bundled_script(NSString *name)
{
	return [[WKUserScript alloc]
		  initWithSource:bundled_text(
					 [name stringByAppendingString:@".js"])
		   injectionTime:WKUserScriptInjectionTimeAtDocumentEnd
		forMainFrameOnly:YES
		  inContentWorld:WKContentWorld.defaultClientWorld];
}

- (instancetype)initWithFrame:(NSRect)frame
{
	WKWebViewConfiguration *config = [WKWebViewConfiguration new];
	PageMessages *messages = [PageMessages new];

	/* Documents are untrusted. Only our isolated scripts may run. */
	config.defaultWebpagePreferences.allowsContentJavaScript = NO;
	config.websiteDataStore = WKWebsiteDataStore.nonPersistentDataStore;
	for (NSString *name in @[@"highlight.min", @"mathjax", @"viewer"])
		[config.userContentController
			addUserScript:bundled_script(name)];
	for (NSString *name in @[@"copy", @"scrolled"])
		[config.userContentController
			addScriptMessageHandler:messages
				   contentWorld:WKContentWorld.defaultClientWorld
					   name:name];

	self = [super initWithFrame:frame configuration:config];
	if (!self)
		return nil;

	messages.view = self;
	self.navigationDelegate = self;
	[NSNotificationCenter.defaultCenter
		addObserver:self
		   selector:@selector(applyStyle)
		       name:NSUserDefaultsDidChangeNotification
		     object:nil];
	[self loadViewer];
	return self;
}

/* The find bar asks for this to decide whether to offer Replace. */
- (BOOL)isEditable
{
	return NO;
}

- (FindMatch *)findMatch:(NSUInteger)index
{
	FindMatch *match = [FindMatch new];

	match.index = index;
	match.containingView = self;
	return match;
}

- (void)findMatchesForString:(NSString *)string
	     relativeToMatch:(id)match
		 findOptions:(NSUInteger)options
		  maxResults:(NSUInteger)max
	     resultCollector:(void (^)(NSArray *, BOOL))collect
{
	NSUInteger webkit = (options & BarIgnoreCase ? FindIgnoreCase : 0) |
			    (options & BarStartsWith ? FindAtWordStarts : 0);

	(void)match;
	/*
	 * Find Next without the bar asks for one match, which this shows. It has
	 * no place in a list, so the bar going to it changes nothing.
	 */
	if (max == 1) {
		[self _findString:string
			  options:webkit | FindWrapAround | FindShowIndicator |
				  (options & BarBackwards ? FindBackwards : 0)
			 maxCount:1];
		collect(@[[self findMatch:NSNotFound]], NO);
		return;
	}
	/* WebKit's own version is only good for counting. */
	[super findMatchesForString:string
		    relativeToMatch:nil
			findOptions:options
			 maxResults:MaxMatches
		    resultCollector:^(NSArray *found, BOOL wrapped) {
			    NSMutableArray *matches = [NSMutableArray new];

			    self->_findString = string;
			    self->_findOptions = webkit;
			    self->_matchCount = found.count;
			    self->_shownMatch = NSNotFound;
			    for (NSUInteger i = 0; i < found.count; i++)
				    [matches addObject:[self findMatch:i]];
			    if (!found.count)
				    [self _hideFindUI];
			    collect(matches, wrapped);
		    }];
}

/*
 * WebKit finds forward or back from the selection, which is the match it
 * showed last, so the bar's place in the list turns into steps.
 */
- (void)scrollFindMatchToVisible:(FindMatch *)match
{
	NSUInteger options = _findOptions | FindWrapAround | FindShowOverlay |
			     FindShowIndicator;
	NSInteger steps = 1;

	if (match.index == NSNotFound || !_matchCount)
		return;
	if (_shownMatch == NSNotFound) {
		[self call:@"startFind()" with:@{}];
	} else {
		[self call:@"showMatch()" with:@{}];
		steps = (NSInteger)((match.index + _matchCount - _shownMatch) %
				    _matchCount);
		if (steps > (NSInteger)_matchCount / 2)
			steps -= (NSInteger)_matchCount;
	}
	for (; steps > 0; steps--)
		[self _findString:_findString
			  options:options
			 maxCount:MaxMatches];
	for (; steps < 0; steps++)
		[self _findString:_findString
			  options:options | FindBackwards
			 maxCount:MaxMatches];
	_shownMatch = match.index;
}

/* WebKit already selects each match it shows. */
- (void)selectFindMatch:(id)match completionHandler:(void (^)(void))done
{
	(void)match;
	if (done)
		done();
}

- (void)hideFindMatches
{
	[self _hideFindUI];
	[self call:@"endFind()" with:@{}];
}

- (void)createPDF:(void (^)(NSData *, NSError *))done
{
	[self call:@"await preparePDF()"
		with:@{}
		then:^(id result) {
			(void)result;
			[self createPDFWithConfiguration:nil
				       completionHandler:done];
		}];
}

- (void)createHTML:(NSString *)title then:(void (^)(NSString *))done
{
	NSString *css = [bundled_text(@"github-markdown.css")
		stringByAppendingString:bundled_text(@"viewer.css")];

	[self call:@"return localImages()"
		with:@{}
		then:^(NSArray *sources) {
			NSMutableDictionary *images = [NSMutableDictionary new];

			for (NSString *source in sources)
				images[source] =
					data_url([NSURL URLWithString:source]);
			[self call:@"return exportPage(title, css, images)"
				with:@{
					@"title": title,
					@"css": css,
					@"images": images,
				}
				then:done];
		}];
}

- (void)loadViewer
{
	NSURL *page = [NSBundle.mainBundle URLForResource:@"viewer"
					    withExtension:@"html"];

	/*
	 * An HTML string with a file base URL cannot load local images, so
	 * load a real file. Documents may use images from any folder, which
	 * is why read access covers the whole disk.
	 */
	_ready = NO;
	_loadExpected = YES;
	[self loadFileURL:page
		allowingReadAccessToURL:[NSURL fileURLWithPath:@"/"]];
}

- (void)showMarkdown:(NSString *)markdown fileURL:(NSURL *)fileURL
{
	NSData *text = [markdown dataUsingEncoding:NSUTF8StringEncoding
			      allowLossyConversion:YES];
	char *html = markdown_to_html(text.bytes, text.length);

	_html = html ? @(html) : @"";
	/*
	 * Finder previews get a file reference URL. Relative paths need the
	 * real location, as WebKit cannot resolve them against a file number.
	 */
	_fileURL = fileURL.filePathURL;
	free(html);
	[self render];
}

- (void)render
{
	void (^rendered)(void) = self.onRender;

	if (!_ready || !_html)
		return;
	[self call:@"render(html, base)"
		with:@{
			@"html": _html,
			@"base": _fileURL.absoluteString,
		}
		then:^(id result) {
			(void)result;
			if (rendered)
				rendered();
		}];
	if (_anchor)
		[self showAnchor:_anchor];
	_anchor = nil;
}

- (void)showAnchor:(NSString *)name
{
	/* A new window has no page yet, so render scrolls once it has. */
	if (!_ready) {
		_anchor = name;
		return;
	}
	[self call:@"scrollToAnchor(name)" with:@{ @"name": name }];
}

- (void)applyStyle
{
	NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
	NSArray *keys = @[BodyFontsKey, CodeFontsKey, FontSizeKey, MaxWidthKey];

	/* Defaults can change on any thread, but WebKit is main only. */
	if (!NSThread.isMainThread) {
		dispatch_async(dispatch_get_main_queue(), ^{
			[self applyStyle];
		});
		return;
	}
	if (!_ready)
		return;
	[self call:@"applyStyle(style)"
		with:@{
			@"style": [defaults dictionaryWithValuesForKeys:keys]
		}];
}

- (void)call:(NSString *)script with:(NSDictionary *)arguments
{
	[self call:script with:arguments then:nil];
}

- (void)call:(NSString *)script
	with:(NSDictionary *)arguments
	then:(void (^)(id result))done
{
	[self callAsyncJavaScript:script
			arguments:arguments
			  inFrame:nil
		   inContentWorld:WKContentWorld.defaultClientWorld
		completionHandler:^(id result, NSError *error) {
			if (error)
				NSLog(@"%@ failed: %@", script, error);
			if (done)
				done(result);
		}];
}

- (void)webView:(WKWebView *)webView
	didFinishNavigation:(WKNavigation *)navigation
{
	(void)webView;
	(void)navigation;
	_ready = YES;
	[self applyStyle];
	[self render];
}

- (void)webViewWebContentProcessDidTerminate:(WKWebView *)webView
{
	(void)webView;
	[self loadViewer];
}

- (void)webView:(WKWebView *)webView
	decidePolicyForNavigationAction:(WKNavigationAction *)action
			decisionHandler:
				(void (^)(WKNavigationActionPolicy))decide
{
	(void)webView;
	/* The viewer page is the only thing this view ever navigates to. */
	if (_loadExpected) {
		_loadExpected = NO;
		decide(WKNavigationActionPolicyAllow);
		return;
	}
	decide(WKNavigationActionPolicyCancel);
	if (action.navigationType == WKNavigationTypeLinkActivated)
		[self followLink:action.request.URL];
}

- (void)followLink:(NSURL *)url
{
	NSDocumentController *documents =
		NSDocumentController.sharedDocumentController;
	NSArray *external = @[@"http", @"https", @"mailto"];
	NSString *anchor = url.fragment.stringByRemovingPercentEncoding;
	NSURL *file;
	NSString *type;

	if ([external containsObject:url.scheme.lowercaseString]) {
		[NSWorkspace.sharedWorkspace openURL:url];
		return;
	}
	if (!url.fileURL)
		return;

	file = [NSURL fileURLWithPath:url.path];
	if ([file.path isEqualToString:_fileURL.path]) {
		[self showAnchor:anchor ? anchor : @""];
		return;
	}
	if (![file checkResourceIsReachableAndReturnError:NULL]) {
		NSBeep();
		return;
	}

	type = [documents typeForContentsOfURL:file error:NULL];
	if (type && [documents documentClassForType:type]) {
		[Document openFile:file anchor:anchor];
		return;
	}
	/* Opening it could run a program the document's author picked. */
	[NSWorkspace.sharedWorkspace activateFileViewerSelectingURLs:@[file]];
}

@end
