#import "MarkdownView.h"

#import "Settings.h"
#include "markdown.h"

@interface MarkdownView () <WKNavigationDelegate>
@end

@implementation MarkdownView {
	NSString *_html;
	NSURL *_fileURL;
	BOOL _loadExpected;
	BOOL _ready;
}

static WKUserScript *bundled_script(NSString *name)
{
	NSURL *url = [NSBundle.mainBundle URLForResource:name
					   withExtension:@"js"];
	NSString *source = [NSString
		stringWithContentsOfURL:url
			       encoding:NSUTF8StringEncoding
				  error:NULL];

	NSCAssert(source, @"missing resource %@.js", name);
	return [[WKUserScript alloc]
		  initWithSource:source
		   injectionTime:WKUserScriptInjectionTimeAtDocumentEnd
		forMainFrameOnly:YES
		  inContentWorld:WKContentWorld.defaultClientWorld];
}

- (instancetype)initWithFrame:(NSRect)frame
{
	WKWebViewConfiguration *config = [WKWebViewConfiguration new];

	/* Documents are untrusted. Only our isolated scripts may run. */
	config.defaultWebpagePreferences.allowsContentJavaScript = NO;
	config.websiteDataStore = WKWebsiteDataStore.nonPersistentDataStore;
	for (NSString *name in @[@"highlight.min", @"viewer"])
		[config.userContentController
			addUserScript:bundled_script(name)];

	self = [super initWithFrame:frame configuration:config];
	if (!self)
		return nil;

	self.navigationDelegate = self;
	[NSNotificationCenter.defaultCenter
		addObserver:self
		   selector:@selector(applyStyle)
		       name:NSUserDefaultsDidChangeNotification
		     object:nil];
	[self loadViewer];
	return self;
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
	_fileURL = fileURL;
	free(html);
	[self render];
}

- (void)render
{
	if (!_ready || !_html)
		return;
	[self call:@"render(html, base)"
		with:@{
			@"html": _html,
			@"base": _fileURL.absoluteString,
		}];
}

- (void)applyStyle
{
	NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
	NSArray *keys = @[BodyFontKey, CodeFontKey, FontSizeKey, MaxWidthKey];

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
	[self callAsyncJavaScript:script
			arguments:arguments
			  inFrame:nil
		   inContentWorld:WKContentWorld.defaultClientWorld
		completionHandler:^(id result, NSError *error) {
			(void)result;
			if (error)
				NSLog(@"%@ failed: %@", script, error);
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
		NSString *anchor = url.fragment.stringByRemovingPercentEncoding;

		[self call:@"scrollToAnchor(name)"
			with:@{ @"name": anchor ? anchor : @"" }];
		return;
	}
	if (![file checkResourceIsReachableAndReturnError:NULL]) {
		NSBeep();
		return;
	}

	type = [documents typeForContentsOfURL:file error:NULL];
	if (type && [documents documentClassForType:type]) {
		[documents
			openDocumentWithContentsOfURL:file
					      display:YES
				    completionHandler:^(NSDocument *document,
							BOOL alreadyOpen,
							NSError *error) {
					    (void)document;
					    (void)alreadyOpen;
					    if (error)
						    [NSApp presentError:error];
				    }];
		return;
	}
	/* Opening it could run a program the document's author picked. */
	[NSWorkspace.sharedWorkspace activateFileViewerSelectingURLs:@[file]];
}

@end
