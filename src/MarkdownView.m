#import "MarkdownView.h"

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
	if (!_ready || !_html)
		return;
	[self call:@"render(html, base)"
		with:@{
			@"html": _html,
			@"base": _fileURL.absoluteString,
		}
		then:self.onRender];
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
	then:(void (^)(void))done
{
	[self callAsyncJavaScript:script
			arguments:arguments
			  inFrame:nil
		   inContentWorld:WKContentWorld.defaultClientWorld
		completionHandler:^(id result, NSError *error) {
			(void)result;
			if (error)
				NSLog(@"%@ failed: %@", script, error);
			if (done)
				done();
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
		[Document openFile:file];
		return;
	}
	/* Opening it could run a program the document's author picked. */
	[NSWorkspace.sharedWorkspace activateFileViewerSelectingURLs:@[file]];
}

@end
