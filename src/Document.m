#import "Document.h"

#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

#import "FindContainer.h"
#import "MarkdownView.h"
#import "Settings.h"

@implementation Document {
	NSString *_markdown;
	MarkdownView *_view;
	NSTextFinder *_finder;
}

+ (void)openFile:(NSURL *)url anchor:(NSString *)anchor
{
	[NSDocumentController.sharedDocumentController
		openDocumentWithContentsOfURL:url
				      display:YES
			    completionHandler:^(NSDocument *document,
						BOOL alreadyOpen,
						NSError *error) {
				    (void)alreadyOpen;
				    if (error)
					    [NSApp presentError:error];
				    else if (anchor)
					    [((Document *)document)->_view
						    showAnchor:anchor];
			    }];
}

+ (BOOL)autosavesInPlace
{
	return NO;
}

- (BOOL)readFromData:(NSData *)data
	      ofType:(NSString *)type
	       error:(NSError **)error
{
	NSString *text = markdown_from_data(data, error);

	(void)type;
	if (!text)
		return NO;
	_markdown = text;
	[_finder noteClientStringWillChange];
	[_view showMarkdown:_markdown fileURL:self.fileURL];
	return YES;
}

- (void)makeWindowControllers
{
	NSWindowStyleMask style =
		NSWindowStyleMaskTitled | NSWindowStyleMaskClosable |
		NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable;
	NSWindow *window = [[NSWindow alloc]
		initWithContentRect:NSMakeRect(0, 0, 900, 1000)
			  styleMask:style
			    backing:NSBackingStoreBuffered
			      defer:YES];
	FindContainer *content;

	_view = [[MarkdownView alloc] initWithFrame:NSZeroRect];
	[_view showMarkdown:_markdown fileURL:self.fileURL];
	content = [[FindContainer alloc] initWithWebView:_view];
	_finder = content.finder;
	window.contentView = content;
	/* The title bar shows this color while it blends into the page. */
	[window bind:@"backgroundColor"
		   toObject:_view
		withKeyPath:@"underPageBackgroundColor"
		    options:nil];
	window.contentMinSize = NSMakeSize(320, 240);
	[window center];
	[window setFrameAutosaveName:@"Document"];
	[self addWindowController:[[NSWindowController alloc]
					  initWithWindow:window]];
}

- (void)performTextFinderAction:(NSMenuItem *)item
{
	[_finder performAction:item.tag];
}

- (BOOL)validateUserInterfaceItem:(id<NSValidatedUserInterfaceItem>)item
{
	if (item.action == @selector(performTextFinderAction:))
		return [_finder validateAction:item.tag];
	return [super validateUserInterfaceItem:item];
}

/* NSDocument would print pages, but the export is one long page. */
- (void)saveDocumentToPDF:(id)sender
{
	(void)sender;
	[self exportAs:UTTypePDF
		  then:^(NSURL *url) {
			  [self writePDFToURL:url];
		  }];
}

- (void)exportHTML:(id)sender
{
	(void)sender;
	[self exportAs:UTTypeHTML
		  then:^(NSURL *url) {
			  [self writeHTMLToURL:url];
		  }];
}

/* Ask where to export, next to the document unless the user goes elsewhere. */
- (void)exportAs:(UTType *)type then:(void (^)(NSURL *url))write
{
	NSSavePanel *panel = [NSSavePanel savePanel];

	panel.allowedContentTypes = @[type];
	panel.directoryURL = self.fileURL.URLByDeletingLastPathComponent;
	panel.nameFieldStringValue = self.title;
	[panel beginSheetModalForWindow:self.windowForSheet
		      completionHandler:^(NSModalResponse response) {
			      if (response == NSModalResponseOK)
				      write(panel.URL);
		      }];
}

/* the file name without its extension */
- (NSString *)title
{
	return self.fileURL.lastPathComponent.stringByDeletingPathExtension;
}

- (void)writeHTMLToURL:(NSURL *)url
{
	[_view createHTML:self.title
		     then:^(NSString *html) {
			     NSError *error;

			     if (![html writeToURL:url
					 atomically:YES
					   encoding:NSUTF8StringEncoding
					      error:&error])
				     [self presentError:error];
		     }];
}

- (void)writePDFToURL:(NSURL *)url
{
	double width =
		MIN(NSWidth(_view.bounds), [NSUserDefaults.standardUserDefaults
						   doubleForKey:MaxWidthKey]);
	MarkdownView *view =
		[[MarkdownView alloc] initWithFrame:NSMakeRect(0, 0, width, 1)];
	/*
	 * Nothing else holds the view, so it holds itself through this block
	 * until the PDF is written. Assigned directly, clang would warn.
	 */
	void (^render)(void) = ^{
		[view createPDF:^(NSData *pdf, NSError *error) {
			view.onRender = nil;
			if (!pdf || ![pdf writeToURL:url
					     options:NSDataWritingAtomic
					       error:&error])
				[self presentError:error];
		}];
	};

	/* Paper is white, so the PDF is light even in Dark Mode. */
	view.appearance = [NSAppearance appearanceNamed:NSAppearanceNameAqua];
	view.onRender = render;
	[view showMarkdown:_markdown fileURL:self.fileURL];
}

- (void)setFileURL:(NSURL *)fileURL
{
	[super setFileURL:fileURL];
	/* Relative images must follow a file that was moved. */
	if (_view && fileURL)
		[_view showMarkdown:_markdown fileURL:fileURL];
}

- (void)presentedItemDidChange
{
	dispatch_async(dispatch_get_main_queue(), ^{
		[self reloadIfModified];
	});
}

- (void)reloadIfModified
{
	NSDictionary *attributes = [NSFileManager.defaultManager
		attributesOfItemAtPath:self.fileURL.path
				 error:NULL];
	NSDate *modified = attributes.fileModificationDate;

	/*
	 * Reading the file triggers another notification, as do changes to
	 * its metadata. Without this check each reload causes the next one,
	 * which keeps clearing the selection and the scroll position.
	 *
	 * The date is missing while another program is between deleting and
	 * rewriting the file. Keep the old text until it is back.
	 */
	if (!modified || [modified isEqualToDate:self.fileModificationDate])
		return;
	[self revertToContentsOfURL:self.fileURL
			     ofType:self.fileType
			      error:NULL];
}

@end
