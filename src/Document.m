#import "Document.h"

#import "MarkdownView.h"

@implementation Document {
	NSString *_markdown;
	MarkdownView *_view;
}

+ (BOOL)autosavesInPlace
{
	return NO;
}

- (BOOL)readFromData:(NSData *)data
	      ofType:(NSString *)type
	       error:(NSError **)error
{
	NSString *text = [[NSString alloc] initWithData:data
					       encoding:NSUTF8StringEncoding];

	(void)type;
	/* Detection can mistake short UTF-8 text, so it is only a fallback. */
	if (!text)
		[NSString stringEncodingForData:data
				encodingOptions:nil
				convertedString:&text
			    usedLossyConversion:NULL];
	if (!text) {
		if (error)
			*error = [NSError
				errorWithDomain:NSCocoaErrorDomain
					   code:NSFileReadUnknownStringEncodingError
				       userInfo:nil];
		return NO;
	}
	_markdown = text;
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

	_view = [[MarkdownView alloc] initWithFrame:NSZeroRect];
	[_view showMarkdown:_markdown fileURL:self.fileURL];
	window.contentView = _view;
	window.contentMinSize = NSMakeSize(320, 240);
	[window center];
	[window setFrameAutosaveName:@"Document"];
	[self addWindowController:[[NSWindowController alloc]
					  initWithWindow:window]];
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
