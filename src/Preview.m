#import "Preview.h"

#import "MarkdownView.h"
#import "Settings.h"

@implementation PreviewController

- (void)loadView
{
	/* Share host app's defaults suite (extension ID is <app-id>.<ext>). */
	[NSUserDefaults.standardUserDefaults
		addSuiteNamed:NSBundle.mainBundle.bundleIdentifier
				      .stringByDeletingPathExtension];
	[SettingsController registerDefaults];
	self.view = [[MarkdownView alloc] initWithFrame:NSZeroRect];
	self.preferredContentSize = NSMakeSize(900, 1000);
}

- (void)preparePreviewOfFileAtURL:(NSURL *)url
		completionHandler:(void (^)(NSError *))handler
{
	MarkdownView *view = (MarkdownView *)self.view;
	__weak MarkdownView *weak_view = view;
	NSError *error;
	NSData *data = [NSData dataWithContentsOfURL:url
					     options:0
					       error:&error];
	NSString *text = data ? markdown_from_data(data, &error) : nil;

	if (!text) {
		handler(error);
		return;
	}
	/*
	 * Delay completion until first render to avoid flashing. Clear the
	 * callback so it fires once even if the WebContent process restarts.
	 */
	view.onRender = ^{
		weak_view.onRender = nil;
		handler(nil);
	};
	[view showMarkdown:text fileURL:url];
}

@end
