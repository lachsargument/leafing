#import "Preview.h"

#import "MarkdownView.h"
#import "Settings.h"

@implementation PreviewController

- (void)loadView
{
	/*
	 * The extension has its own user defaults, so add those of the app. Its
	 * identifier is that of the app plus one part, as macOS requires.
	 */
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
	 * Quick Look shows the view after this, so wait to avoid a flash. The
	 * page renders again if its process dies, but this may run only once.
	 */
	view.onRender = ^{
		weak_view.onRender = nil;
		handler(nil);
	};
	[view showMarkdown:text fileURL:url];
}

@end
