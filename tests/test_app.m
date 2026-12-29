/*
 * End-to-end check: opens real files through NSDocumentController and looks
 * at the page that results.
 */
#import <Cocoa/Cocoa.h>
#import <WebKit/WebKit.h>
#include <unistd.h>

#import "AppDelegate.h"
#import "Preview.h"
#import "Document.h"
#import "FontList.h"
#import "MarkdownView.h"
#import "Panels.h"
#import "Settings.h"
#import "Shortcut.h"
#import <objc/runtime.h>

static int failures;

static BOOL wait_until(BOOL (^done)(void))
{
	NSDate *limit = [NSDate dateWithTimeIntervalSinceNow:4];

	while (!done()) {
		if (limit.timeIntervalSinceNow < 0)
			return NO;
		[NSRunLoop.currentRunLoop
			runUntilDate:[NSDate dateWithTimeIntervalSinceNow:.02]];
	}
	return YES;
}

static BOOL is_true(WKWebView *view, NSString *js)
{
	__block id value;
	__block BOOL finished = NO;
	NSString *body = [NSString stringWithFormat:@"return !!(%@)", js];

	[view callAsyncJavaScript:body
			arguments:nil
			  inFrame:nil
		   inContentWorld:WKContentWorld.defaultClientWorld
		completionHandler:^(id result, NSError *error) {
			value = error ? nil : result;
			finished = YES;
		}];
	wait_until(^{
		return finished;
	});
	return [value boolValue];
}

static void check(WKWebView *view, NSString *what, NSString *js)
{
	BOOL ok = wait_until(^{
		return is_true(view, js);
	});

	if (!ok) {
		fprintf(stderr, "FAIL: %s\n  %s\n", what.UTF8String,
			js.UTF8String);
		failures++;
	}
}

static id find_view(NSView *view, Class class)
{
	id found = [view isKindOfClass:class] ? view : nil;

	for (NSView *child in view.subviews)
		found = found ? found : find_view(child, class);
	return found;
}

static WKWebView *open_document(NSURL *url)
{
	__block NSDocument *opened;

	[NSDocumentController.sharedDocumentController
		openDocumentWithContentsOfURL:url
				      display:NO
			    completionHandler:^(NSDocument *document,
						BOOL wasOpen, NSError *error) {
				    (void)wasOpen;
				    if (error)
					    NSLog(@"open failed: %@", error);
				    opened = document;
			    }];
	wait_until(^{
		return (BOOL)(opened != nil);
	});
	if (!opened.windowControllers.count)
		[opened makeWindowControllers];
	return find_view(
		opened.windowControllers.firstObject.window.contentView,
		WKWebView.class);
}

static void write_text(NSString *text, NSURL *url, BOOL atomically)
{
	NSError *error;

	if (![text writeToURL:url
		    atomically:atomically
		      encoding:NSUTF8StringEncoding
			 error:&error])
		NSLog(@"write failed: %@", error);
}

static void test_rendering(WKWebView *view)
{
	check(view, @"alert",
	      @"document.querySelector('.markdown-alert-warning > "
	       "p:last-child').textContent.trim() === 'Careful'");
	check(view, @"alert icon",
	      @"document.querySelector('.markdown-alert-warning "
	       ".octicon-alert').getBoundingClientRect().width === 16");
	check(view, @"alert marker needs its own line",
	      @"[...document.querySelectorAll('blockquote')].some("
	       "q => q.textContent.includes('[!NOTE] same line'))");
	check(view, @"heading ids",
	      @"document.querySelector('h1').id === '中文-title_a-b' && "
	       "document.getElementById('中文-title_a-b-1')");
	check(view, @"task list",
	      @"document.querySelectorAll('.contains-task-list > "
	       ".task-list-item > .task-list-item-checkbox').length === 2");
	check(view, @"highlighted code",
	      @"document.querySelector('.hljs-type, .hljs-keyword')");
	check(view, @"unlabelled code stays plain",
	      @"!document.querySelectorAll('pre > code')[1].children.length");
	check(view, @"image next to the document",
	      @"document.getElementById('near').naturalWidth === 1");
	check(view, @"image in a parent folder",
	      @"document.getElementById('up').naturalWidth === 1");
	check(view, @"inline math",
	      @"document.querySelectorAll('.js-inline-math > math').length "
	       "=== 2 && document.querySelector('[data-latex=\"F_{X}\"]')");
	check(view, @"dollars that are not math",
	      @"['a$x$b', '$5 and $6', '$z$'].every(t => "
	       "document.body.textContent.includes(t)) && "
	       "document.querySelector('a[href=\"#\"]').textContent === '$y$'");
	check(view, @"display math",
	      @"document.querySelectorAll('.js-display-math > "
	       "math[display=block]').length === 2");
	check(view, @"math columns align as on GitHub",
	      @"document.querySelector('mtd').style.textAlign === 'left'");
	check(view, @"math error shows the source",
	      @"document.querySelector('.flash-error').textContent === "
	       "'Missing close brace' && document.querySelector("
	       "'.flash-error + pre').textContent === '$\\\\frac{1}{$'");
	check(view, @"page scripts stay off",
	      @"!document.documentElement.dataset.ran");
}

/* A reload replaces the page content, which drops selection and scrolling. */
static void test_idle(WKWebView *view)
{
	NSDate *end;

	check(view, @"select text",
	      @"(getSelection().selectAllChildren(document.querySelector('h1')),"
	       " getSelection().toString().length > 0)");
	check(view, @"scroll code sideways",
	      @"(document.querySelector('pre').scrollLeft = 50, "
	       "document.querySelector('pre').scrollLeft === 50)");
	end = [NSDate dateWithTimeIntervalSinceNow:3];
	wait_until(^{
		return (BOOL)(end.timeIntervalSinceNow < 0);
	});
	check(view, @"selection stays while the file is unchanged",
	      @"getSelection().toString().length > 0");
	check(view, @"code stays scrolled while the file is unchanged",
	      @"document.querySelector('pre').scrollLeft === 50");
}

static void test_reload(WKWebView *view, NSURL *url)
{
	NSFileManager *files = NSFileManager.defaultManager;
	NSURL *backup = [url URLByAppendingPathExtension:@"bak"];
	NSString *tall = [@"" stringByPaddingToLength:4000
					   withString:@"line\n\n"
				      startingAtIndex:0];

	write_text([tall stringByAppendingString:@"in-place"], url, NO);
	check(view, @"reload after in-place write",
	      @"document.body.textContent.includes('in-place')");
	check(view, @"scroll down", @"(scrollTo(0, 500), scrollY === 500)");
	write_text([tall stringByAppendingString:@"atomic"], url, YES);
	check(view, @"reload after atomic write",
	      @"document.body.textContent.includes('atomic')");
	check(view, @"reload keeps scroll position", @"scrollY === 500");

	/* some editors move the old file away and write a new one */
	[files moveItemAtURL:url toURL:backup error:NULL];
	write_text([tall stringByAppendingString:@"renamed"], url, NO);
	[files removeItemAtURL:backup error:NULL];
	check(view, @"reload after rename and rewrite",
	      @"document.body.textContent.includes('renamed')");
	write_text([tall stringByAppendingString:@"still followed"], url, NO);
	check(view, @"reload after a later write",
	      @"document.body.textContent.includes('still followed')");
}

static void expect(const char *what, BOOL ok)
{
	if (ok)
		return;
	fprintf(stderr, "FAIL: %s\n", what);
	failures++;
}

static void test_copy_button(WKWebView *view)
{
	/* Leave the clipboard of whoever runs the tests alone. */
	NSPasteboard *board = [NSPasteboard pasteboardWithUniqueName];
	Method method = class_getClassMethod(NSPasteboard.class,
					     @selector(generalPasteboard));
	IMP original = method_setImplementation(
		method, imp_implementationWithBlock(^(id self) {
			(void)self;
			return board;
		}));

	/* the sample also has <pre> blocks that are not code blocks */
	check(view, @"copy button on each code block",
	      @"document.querySelectorAll('.code-block > pre + .copy-button')"
	       ".length === 2");
	is_true(view, @"document.querySelectorAll('.copy-button')[1].click()");
	expect("copied code", wait_until(^{
		       return [[board stringForType:NSPasteboardTypeString]
			       isEqualToString:@"int x;"];
	       }));
	method_setImplementation(method, original);
	[board releaseGlobally];
}

/* the color at the top left of a PDF page */
static NSColor *pdf_corner(NSPDFImageRep *pdf)
{
	NSRect page = pdf.bounds;
	NSBitmapImageRep *pixel = [[NSBitmapImageRep alloc]
		initWithBitmapDataPlanes:NULL
			      pixelsWide:1
			      pixelsHigh:1
			   bitsPerSample:8
			 samplesPerPixel:4
				hasAlpha:YES
				isPlanar:NO
			  colorSpaceName:NSDeviceRGBColorSpace
			     bytesPerRow:0
			    bitsPerPixel:0];

	[NSGraphicsContext saveGraphicsState];
	NSGraphicsContext.currentContext =
		[NSGraphicsContext graphicsContextWithBitmapImageRep:pixel];
	[pdf drawInRect:NSOffsetRect(page, 0, 1 - NSHeight(page))];
	[NSGraphicsContext restoreGraphicsState];
	return [pixel colorAtX:0 y:0];
}

static void test_pdf(WKWebView *view, NSURL *url)
{
	Document *document = [NSDocumentController.sharedDocumentController
		documentForURL:url];
	NSURL *file = [url URLByAppendingPathExtension:@"pdf"];
	__block NSData *data;
	NSPDFImageRep *pdf;

	NSApp.appearance =
		[NSAppearance appearanceNamed:NSAppearanceNameDarkAqua];
	[document writePDFToURL:file];
	expect("PDF written", wait_until(^{
		       data = [NSData dataWithContentsOfURL:file];
		       return (BOOL)(data != nil);
	       }));
	NSApp.appearance = nil;
	pdf = [NSPDFImageRep imageRepWithData:data];
	expect("PDF is one page", pdf.pageCount == 1);
	expect("PDF is as wide as the window",
	       NSWidth(pdf.bounds) == NSWidth(view.bounds));
	/* The window lays the page out as the PDF does once it has the class. */
	expect("code scrolls in the window",
	       is_true(view, @"document.querySelector('pre').scrollWidth > "
			      "document.querySelector('pre').clientWidth"));
	is_true(view, @"document.documentElement.classList.add('pdf')");
	expect("code wraps in the PDF",
	       is_true(view, @"document.querySelector('pre').scrollWidth <= "
			      "document.querySelector('pre').clientWidth"));
	expect("PDF holds the whole document",
	       is_true(view,
		       [NSString stringWithFormat:@"Math.abs(document.body"
						   ".offsetHeight - %g) < 1",
						  NSHeight(pdf.bounds)]));
	is_true(view, @"document.documentElement.classList.remove('pdf')");
	expect("PDF is light in Dark Mode",
	       pdf_corner(pdf).brightnessComponent > .99);
}

static void test_html(NSURL *url)
{
	Document *document = [NSDocumentController.sharedDocumentController
		documentForURL:url];
	NSURL *file = [url URLByAppendingPathExtension:@"html"];
	__block NSString *html;

	[document writeHTMLToURL:file];
	expect("HTML written", wait_until(^{
		       html = [NSString
			       stringWithContentsOfURL:file
					      encoding:NSUTF8StringEncoding
						 error:NULL];
		       return (BOOL)(html != nil);
	       }));
	expect("HTML titled after the file",
	       [html containsString:@"<title>first file</title>"]);
	expect("HTML has the styles", [html containsString:@".markdown-alert"]);
	expect("HTML blocks scripts",
	       [html containsString:@"content=\"default-src 'none'"]);
	expect("HTML holds both local images",
	       [html componentsSeparatedByString:@"src=\"data:image/png;"]
			       .count == 3);
	expect("HTML has no copy buttons", ![html containsString:@"<button"]);
}

static BOOL matches_page(WKWebView *view, NSColor *color)
{
	NSColor *rgb = [color colorUsingColorSpace:NSColorSpace.sRGBColorSpace];
	NSString *css = [NSString stringWithFormat:@"rgb(%.0f, %.0f, %.0f)",
						   rgb.redComponent * 255,
						   rgb.greenComponent * 255,
						   rgb.blueComponent * 255];

	return is_true(
		view,
		[NSString stringWithFormat:@"getComputedStyle(document.body)"
					    ".backgroundColor === '%@'",
					   css]);
}

static void test_title_bar(WKWebView *view)
{
	NSWindow *window = view.window;

	/*
	 * WebKit stops reporting scrolls a few seconds after a page is off
	 * screen. A clear window counts as on screen without disturbing anyone.
	 */
	window.alphaValue = 0;
	window.ignoresMouseEvents = YES;
	[window orderFrontRegardless];

	for (NSAppearanceName name in
	     @[NSAppearanceNameDarkAqua, NSAppearanceNameAqua]) {
		window.appearance = [NSAppearance appearanceNamed:name];
		expect("title bar has the color of the page", wait_until(^{
			       return matches_page(view,
						   window.backgroundColor);
		       }));
	}
	window.appearance = nil;

	for (int i = 0; i < 2; i++) {
		is_true(view, @"scrollTo(0, 0)");
		expect("title bar blends in at the top", wait_until(^{
			       return window.titlebarAppearsTransparent;
		       }));
		is_true(view, @"scrollTo(0, 300)");
		expect("title bar is opaque above scrolled text", wait_until(^{
			       return (BOOL)!window.titlebarAppearsTransparent;
		       }));
	}
}

static NSMenuItem *menu_item(NSString *title)
{
	for (NSMenuItem *menu in NSApp.mainMenu.itemArray)
		if ([menu.submenu itemWithTitle:title])
			return [menu.submenu itemWithTitle:title];
	return nil;
}

/* AppKit silently uses only the first of two items with the same keys. */
static void test_shortcuts(void)
{
	NSMutableSet *seen = [NSMutableSet new];

	for (NSMenuItem *menu in NSApp.mainMenu.itemArray)
		for (NSMenuItem *item in menu.submenu.itemArray) {
			NSString *keys = [NSString
				stringWithFormat:
					@"%lu %@",
					(unsigned long)
						item.keyEquivalentModifierMask,
					item.keyEquivalent];

			if (!item.keyEquivalent.length)
				continue;
			expect(item.title.UTF8String,
			       ![seen containsObject:keys]);
			[seen addObject:keys];
		}
	expect("window list shortcut",
	       [menu_item(@"Window List").keyEquivalent isEqual:@"l"]);
	expect("file tree shortcut",
	       [menu_item(@"File Tree").keyEquivalent isEqual:@"t"]);
}

/* AppKit adds this menu while launching, so a second one is easy to miss. */
static void test_open_recent(void)
{
	int count = 0;

	for (NSMenuItem *menu in NSApp.mainMenu.itemArray)
		for (NSMenuItem *item in menu.submenu.itemArray)
			count += [item.title isEqual:@"Open Recent"];
	expect("one Open Recent menu", count == 1);
}

static NSEvent *key_down(NSEventModifierFlags flags, unsigned short code)
{
	return [NSEvent keyEventWithType:NSEventTypeKeyDown
				   location:NSZeroPoint
			      modifierFlags:flags
				  timestamp:0
			       windowNumber:0
				    context:nil
				 characters:@"?"
		charactersIgnoringModifiers:@"?"
				  isARepeat:NO
				    keyCode:code];
}

static NSEvent *click_in(NSView *view, NSPoint point)
{
	return [NSEvent mouseEventWithType:NSEventTypeLeftMouseDown
				  location:[view convertPoint:point toView:nil]
			     modifierFlags:0
				 timestamp:0
			      windowNumber:view.window.windowNumber
				   context:nil
			       eventNumber:0
				clickCount:1
				  pressure:1];
}

/* Key codes are positions, so which letter they give depends on the layout. */
static void test_custom_shortcuts(void)
{
	const NSEventModifierFlags command = NSEventModifierFlagCommand;
	NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
	NSMenuItem *list = menu_item(@"Window List");
	NSWindow *window = [[NSWindow alloc]
		initWithContentRect:NSMakeRect(0, 0, 300, 100)
			  styleMask:NSWindowStyleMaskTitled
			    backing:NSBackingStoreBuffered
			      defer:NO];
	ShortcutField *field = [[ShortcutField alloc]
		initWithDefaultsKey:WindowListShortcutKey];
	ShortcutField *second =
		[[ShortcutField alloc] initWithDefaultsKey:FileTreeShortcutKey];
	NSSearchFieldCell *cell = field.cell;
	NSEvent *keys = key_down(command | NSEventModifierFlagOption, 40);
	NSString *letter =
		[keys charactersByApplyingModifiers:0].lowercaseString;
	NSString *wanted = [@"~@" stringByAppendingString:letter];
	NSRect box;

	field.frame = NSMakeRect(20, 60, 150, 22);
	second.frame = NSMakeRect(20, 20, 150, 22);
	[window.contentView addSubview:field];
	[window.contentView addSubview:second];

	expect("shift from an upper case letter",
	       [shortcut_of(menu_item(@"Redo")) isEqual:@"$@z"]);
	expect("default text", [field.stringValue isEqual:@"\u2325\u2318L"]);

	[window makeFirstResponder:field];
	expect("recording asks for keys",
	       !field.stringValue.length &&
		       [field.placeholderString isEqual:@"Press Shortcut"]);
	[field performSelector:@selector(record:) withObject:key_down(0, 40)];
	expect("plain key refused", [shortcut_of(list) isEqual:@"~@l"]);
	[field performSelector:@selector(record:) withObject:keys];
	expect("recorded shortcut reaches the menu",
	       [shortcut_of(list) isEqual:wanted]);
	expect("recording ends with the new shortcut",
	       window.firstResponder != field &&
		       [field.stringValue
			       isEqual:[@"\u2325\u2318"
					       stringByAppendingString:
						       letter.uppercaseString]]);

	[window makeFirstResponder:second];
	[second performSelector:@selector(record:) withObject:keys];
	expect("shortcut in use refused",
	       [second.placeholderString isEqual:@"Used by Window List"] &&
		       [shortcut_of(menu_item(@"File Tree")) isEqual:@"~@t"]);
	[second performSelector:@selector(record:) withObject:key_down(0, 53)];
	expect("escape cancels",
	       window.firstResponder != second &&
		       [second.stringValue isEqual:@"\u2325\u2318T"]);

	[window makeFirstResponder:field];
	[field performSelector:@selector(record:) withObject:key_down(0, 51)];
	expect("delete removes the shortcut",
	       !list.keyEquivalent.length && !field.stringValue.length &&
		       [field.placeholderString isEqual:@"Record Shortcut"]);
	expect("nothing to remove, so no clear button", !cell.cancelButtonCell);
	[defaults removeObjectForKey:WindowListShortcutKey];
	expect("default is back",
	       [shortcut_of(list) isEqual:@"~@l"] && cell.cancelButtonCell);

	box = [cell cancelButtonRectForBounds:field.bounds];
	[field mouseDown:click_in(field,
				  NSMakePoint(NSMidX(box), NSMidY(box)))];
	expect("clear button removes the shortcut",
	       !list.keyEquivalent.length && window.firstResponder != field);
	[defaults removeObjectForKey:WindowListShortcutKey];

	[field mouseDown:click_in(field, NSMakePoint(10, 10))];
	expect("click starts recording", window.firstResponder == field);
	[field performSelector:@selector(record:)
		    withObject:click_in(window.contentView,
					NSMakePoint(290, 90))];
	expect("click elsewhere ends recording",
	       window.firstResponder != field &&
		       [field.stringValue isEqual:@"\u2325\u2318L"]);
}

/* Text fields get these shortcuts only if the menu has them. */
static void test_edit_menu(void)
{
	expect("undo", [menu_item(@"Undo").keyEquivalent isEqual:@"z"]);
	expect("redo", [menu_item(@"Redo").keyEquivalent isEqual:@"Z"]);
	expect("cut", menu_item(@"Cut").action == @selector(cut:));
	expect("copy", menu_item(@"Copy").action == @selector(copy:));
	expect("paste",
	       menu_item(@"Paste").action == @selector(paste:) &&
		       [menu_item(@"Paste").keyEquivalent isEqual:@"v"]);
}

static void send_find(NSDocument *document, NSMenuItem *item)
{
	[NSApp sendAction:@selector(performTextFinderAction:)
		       to:document
		     from:item];
}

static NSMenuItem *find_item(NSTextFinderAction action)
{
	NSMenuItem *item = [NSMenuItem new];

	item.action = @selector(performTextFinderAction:);
	item.tag = action;
	return item;
}

/* whether the page paints the selection as the find bar's match */
#define finding "document.documentElement.classList.contains('finding')"

static void test_find(WKWebView *view)
{
	NSWindow *window = view.window;
	Document *document = window.windowController.document;
	NSObject<NSTextFinderBarContainer> *container = (id)window.contentView;
	NSPasteboard *board =
		[NSPasteboard pasteboardWithName:NSPasteboardNameFind];
	NSString *saved = [board stringForType:NSPasteboardTypeString];
	NSMenuItem *replace = find_item(NSTextFinderActionShowReplaceInterface);
	NSSearchField *field;

	/* WebKit marks the match in a window of its own, so keep it off screen. */
	[window setFrameOrigin:NSMakePoint(-6000, -6000)];
	expect("find bar starts hidden", !container.findBarVisible);
	send_find(document, menu_item(@"Find…"));
	expect("find bar shown", container.findBarVisible);
	expect("find bar offers no Replace",
	       ![document validateUserInterfaceItem:replace]);

	field = find_view(container.findBarView, NSSearchField.class);
	[window makeFirstResponder:field];
	[(NSTextView *)field.currentEditor
		      insertText:@"WIDE"
		replacementRange:NSMakeRange(NSNotFound, 0)];
	check(view, @"typing finds the first match",
	      @"getSelection().toString() === 'wide' && "
	       "getSelection().anchorOffset === 3 && " finding);
	/* As in Safari, only the match gets the yellow, not what is selected. */
	is_true(view, @"document.body.dispatchEvent("
		       "new MouseEvent('mousedown', {bubbles: true}))");
	check(view, @"a click gives selections their color back", @"!" finding);
	for (int i = 0; i < 30; i++)
		send_find(document, menu_item(@"Find Next"));
	check(view, @"code block scrolls sideways to the match",
	      @"getSelection().anchorOffset === 153 && " finding " && "
	       "document.querySelector('pre').scrollLeft > 0 && "
	       "getSelection().getRangeAt(0).getBoundingClientRect().right <= "
	       "document.querySelector('pre').getBoundingClientRect().right");
	send_find(document, find_item(NSTextFinderActionHideFindInterface));
	expect("find bar hidden again", !container.findBarVisible);
	expect("keyboard goes back to the document",
	       window.firstResponder == view);
	expect("typing leaves the document unmodified",
	       !document.documentEdited);
	check(view, @"closing the bar gives the selection its color back",
	      @"!" finding);

	/* Without the bar, Find Next goes on from the match shown last. */
	send_find(document, menu_item(@"Find Next"));
	check(view, @"next match", @"getSelection().anchorOffset === 158");
	send_find(document, menu_item(@"Find Next"));
	check(view, @"match after that",
	      @"getSelection().anchorOffset === 163");
	send_find(document, menu_item(@"Find Previous"));
	check(view, @"previous match", @"getSelection().anchorOffset === 158");

	[board clearContents];
	if (saved)
		[board setString:saved forType:NSPasteboardTypeString];
}

/* The page scrolls to matches far away, and a new search starts on screen. */
static void test_find_far(WKWebView *view)
{
	NSWindow *window = view.window;
	Document *document = window.windowController.document;
	NSObject<NSTextFinderBarContainer> *container = (id)window.contentView;
	NSPasteboard *board =
		[NSPasteboard pasteboardWithName:NSPasteboardNameFind];
	NSString *saved = [board stringForType:NSPasteboardTypeString];
	NSSearchField *field;

	[window setFrameOrigin:NSMakePoint(-6000, -6000)];
	check(view, @"long document shown", @"document.querySelector('h1')");
	send_find(document, menu_item(@"Find…"));
	field = find_view(container.findBarView, NSSearchField.class);
	[window makeFirstResponder:field];
	[field.currentEditor selectAll:nil];
	[(NSTextView *)field.currentEditor
		      insertText:@"lin"
		replacementRange:NSMakeRange(NSNotFound, 0)];
	check(view, @"first match at the top",
	      @"getSelection().toString() === 'lin' && scrollY === 0");
	/* The one before the first is the last, at the bottom. */
	send_find(document, menu_item(@"Find Previous"));
	check(view, @"page scrolls to a match far down",
	      @"(r => scrollY > 0 && r.top >= 0 && r.bottom <= innerHeight)"
	       "(getSelection().getRangeAt(0).getBoundingClientRect())");
	is_true(view, @"scrollTo(0, 1500)");
	[field.currentEditor selectAll:nil];
	[(NSTextView *)field.currentEditor
		      insertText:@"line"
		replacementRange:NSMakeRange(NSNotFound, 0)];
	check(view, @"new search starts at the top of the screen",
	      @"(r => scrollY === 1500 && r.top >= 0 && r.top < 100)"
	       "(getSelection().getRangeAt(0).getBoundingClientRect())");
	send_find(document, find_item(NSTextFinderActionHideFindInterface));
	is_true(view, @"scrollTo(0, 0)");

	[board clearContents];
	if (saved)
		[board setString:saved forType:NSPasteboardTypeString];
}

static void add_labels(NSView *view, NSMutableArray *labels)
{
	if ([view isKindOfClass:NSTextField.class])
		[labels addObject:((NSTextField *)view).stringValue];
	for (NSView *child in view.subviews)
		add_labels(child, labels);
}

/* All rows in one string, with ">" before the selected one. */
static NSString *rows(NSTableView *table)
{
	NSMutableArray *titles = [NSMutableArray new];
	NSInteger row;

	for (row = 0; row < table.numberOfRows; row++) {
		NSMutableArray *labels = [NSMutableArray new];
		NSString *mark = table.selectedRow == row ? @">" : @"";

		add_labels([table viewAtColumn:0 row:row makeIfNecessary:YES],
			   labels);
		[titles addObject:[mark stringByAppendingString:
						  [labels componentsJoinedByString:
								  @" "]]];
	}
	return [titles componentsJoinedByString:@"|"];
}

static void expect_rows(NSTableView *table, NSString *want)
{
	NSString *got = rows(table);

	if (![got isEqualToString:want])
		fprintf(stderr, "  want: %s\n  got:  %s\n", want.UTF8String,
			got.UTF8String);
	expect("rows", [got isEqualToString:want]);
}

/* The hover fill is as tall as the button wants to be, not as it is. */
static void expect_square(NSButton *button)
{
	NSSize size = [button alignmentRectForFrame:button.frame].size;

	expect("icon button is square",
	       size.width > 10 && size.width == size.height &&
		       size.height == button.intrinsicContentSize.height);
}

static void check_hover(NSView *cell)
{
	NSButton *button = find_view(cell, NSButton.class);
	NSEvent *event = [NSApp currentEvent];

	[cell layoutSubtreeIfNeeded];
	expect_square(button);
	[cell mouseEntered:event];
	expect("close button shown below the pointer", button.alphaValue == 1);
	[cell mouseExited:event];
	expect("close button hidden away from the pointer",
	       button.alphaValue == 0);
}

static NSDocument *document_for(WKWebView *view)
{
	return view.window.windowController.document;
}

static void test_filter(FileTreePanel *tree, NSOutlineView *outline)
{
	NSSearchField *filter =
		find_view(tree.contentView, NSSearchField.class);

	/* matches come from folders that were never opened, too */
	filter.stringValue = @"E";
	[filter sendAction:filter.action to:filter.target];
	expect("filter results", wait_until(^{
		       return [rows(outline)
			       isEqual:@"first file.md docs|"
					"other one.md docs|"
					"second.md docs|deep.md sub"];
	       }));
	filter.stringValue = @"DEEP";
	[filter sendAction:filter.action to:filter.target];
	expect("narrower filter", wait_until(^{
		       return [rows(outline) isEqual:@"deep.md sub"];
	       }));
	expect("path below the root on hover",
	       [[[outline viewAtColumn:0 row:0
		       makeIfNecessary:YES] toolTip] isEqual:@"sub/deep.md"]);
	[tree performSelector:@selector(showCurrent)];
	expect("filter cleared", !filter.stringValue.length);
	expect_rows(outline, @"sub|first file.md|other one.md|>second.md");
}

static void test_panels(WKWebView *first, WKWebView *second, NSURL *folder)
{
	NSFileManager *files = NSFileManager.defaultManager;
	WindowListPanel *list = [WindowListPanel new];
	FileTreePanel *tree = [FileTreePanel new];
	NSTableView *table = find_view(list.contentView, NSTableView.class);
	NSOutlineView *outline =
		find_view(tree.contentView, NSOutlineView.class);
	NSURL *sub = [folder URLByAppendingPathComponent:@"sub"];
	NSURL *deep = [sub URLByAppendingPathComponent:@"deep.md"];
	WKWebView *inner;
	NSPopUpButton *folders;
	NSView *bar;

	[list updateForDocument:document_for(second)];
	expect_rows(table, @"first file.md docs|>second.md docs");
	[tree updateForDocument:document_for(second)];
	expect_rows(outline, @"first file.md|other one.md|>second.md");

	[files createDirectoryAtURL:sub
		withIntermediateDirectories:NO
				 attributes:nil
				      error:NULL];
	write_text(@"# Deep\n", deep, NO);
	[tree updateForDocument:document_for(first)];
	expect_rows(outline, @"sub|>first file.md|other one.md|second.md");

	/* a file further down keeps the root and expands its folders */
	inner = open_document(deep);
	[tree updateForDocument:document_for(inner)];
	expect_rows(outline,
		    @"sub|>deep.md|first file.md|other one.md|second.md");
	[tree updateForDocument:document_for(first)];
	expect_rows(outline,
		    @"sub|deep.md|>first file.md|other one.md|second.md");

	[tree.contentView layoutSubtreeIfNeeded];
	folders = find_view(tree.contentView, NSPopUpButton.class);
	expect("folder menu stays inside the panel",
	       NSContainsRect(NSInsetRect(tree.contentView.bounds, 4, 0),
			      [folders convertRect:folders.bounds
					    toView:tree.contentView]));

	/* the last view of the panel is the bar with the filter */
	bar = ((NSStackView *)tree.contentView).arrangedSubviews.lastObject;
	expect_square(((NSStackView *)bar).arrangedSubviews.lastObject);

	/* choosing the parent folder shows it with this one inside */
	expect("folder menu",
	       [folders.titleOfSelectedItem isEqualToString:@"docs"]);
	[folders.menu performActionForItemAtIndex:1];
	expect_rows(outline, @"docs|sub|>first file.md|other one.md|second.md");

	/* going into a folder lasts until another document comes up */
	[tree performSelector:@selector(openNode:)
		   withObject:[outline itemAtRow:1]];
	expect_rows(outline, @"deep.md");
	[tree updateForDocument:document_for(first)];
	expect_rows(outline, @"deep.md");
	[tree updateForDocument:document_for(second)];
	expect_rows(outline, @"sub|first file.md|other one.md|>second.md");

	test_filter(tree, outline);
	[tree updateForDocument:document_for(second)];
	write_text(@"", [folder URLByAppendingPathComponent:@"a new.md"], NO);
	[tree updateForDocument:document_for(second)];
	expect_rows(outline,
		    @"sub|a new.md|first file.md|other one.md|>second.md");

	[list updateForDocument:document_for(second)];
	check_hover([table viewAtColumn:0 row:0 makeIfNecessary:YES]);
	[(NSButton *)find_view([table viewAtColumn:0 row:2 makeIfNecessary:YES],
			       NSButton.class) performClick:nil];
	[list updateForDocument:nil];
	expect_rows(table, @"first file.md docs|second.md docs");
}

/* the text of each font row, or "-" while the list shows GitHub's fonts */
static NSString *font_rows(FontList *list)
{
	NSStackView *rows = list.arrangedSubviews.firstObject;
	NSMutableArray *names = [NSMutableArray new];

	for (NSStackView *row in rows.arrangedSubviews)
		[names addObject:[row isKindOfClass:NSStackView.class] ?
					 [row.arrangedSubviews[0] stringValue] :
					 @"-"];
	return [names componentsJoinedByString:@"|"];
}

static NSStackView *font_row(FontList *list, NSUInteger index)
{
	return ((NSStackView *)list.arrangedSubviews.firstObject)
		.arrangedSubviews[index];
}

/* types into the last row, as if key by key */
static void type_font(FontList *list, NSString *name)
{
	NSStackView *rows = list.arrangedSubviews.firstObject;
	NSTextField *field = ((NSStackView *)rows.arrangedSubviews.lastObject)
				     .arrangedSubviews[0];

	field.stringValue = name;
	[field.delegate
		controlTextDidChange:[NSNotification
					     notificationWithName:@""
							   object:field]];
}

static void test_font_list(WKWebView *view)
{
	NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
	SettingsController *settings = [SettingsController new];
	NSWindow *window = settings.window;
	FontList *list = find_view(window.contentView, FontList.class);
	NSButton *add = list.arrangedSubviews.lastObject;
	id<NSTextFieldDelegate> delegate = (id<NSTextFieldDelegate>)list;
	NSTextView *typed = [NSTextView new];
	NSArray *names, *fonts = @[@"Menlo", @"No Such Font", @"Georgia"];
	NSInteger selected = 0;

	expect("GitHub's fonts by default", [font_rows(list) isEqual:@"-"]);
	[add performClick:nil];
	expect("Add shows an empty field", [font_rows(list) isEqual:@""]);
	expect("new field has the keyboard",
	       window.firstResponder ==
		       [font_row(list, 0).arrangedSubviews[0] currentEditor]);
	[add performClick:nil];
	expect("only one empty field", [font_rows(list) isEqual:@""]);

	type_font(list, @"menlo");
	[add performClick:nil];
	type_font(list, @"No Such Font");
	[add performClick:nil];
	type_font(list, @"Georgia");
	expect("fonts in order, also ones AppKit does not list",
	       [[defaults arrayForKey:BodyFontsKey] isEqual:fonts]);
	check(view, @"page uses the fonts in order",
	      @"getComputedStyle(document.body).fontFamily"
	       ".startsWith('Menlo, \"No Such Font\", Georgia, -apple-system')");

	typed.string = @"men";
	names = [delegate control:add
			   textView:typed
			completions:@[]
		forPartialWordRange:NSMakeRange(0, 3)
		indexOfSelectedItem:&selected];
	expect("names that start alike come first",
	       [names.firstObject isEqual:@"Menlo"]);
	expect("no name is filled in while typing", selected == -1);

	[window.contentView layoutSubtreeIfNeeded];
	expect_square(font_row(list, 1).arrangedSubviews[2]);
	expect("first font cannot move up",
	       ![font_row(list, 0).arrangedSubviews[1] isEnabled]);
	[font_row(list, 2).arrangedSubviews[1] performClick:nil];
	expect("font moves up",
	       [[defaults arrayForKey:BodyFontsKey]
		       isEqual:@[@"Menlo", @"Georgia", @"No Such Font"]]);
	[font_row(list, 1).arrangedSubviews[2] performClick:nil];
	expect("font is removed",
	       [font_rows(list) isEqual:@"menlo|No Such Font"]);

	[add performClick:nil];
	[window makeFirstResponder:nil];
	expect("empty field goes away", wait_until(^{
		       return [font_rows(list) isEqual:@"menlo|No Such Font"];
	       }));

	[add performClick:nil];
	type_font(list, @"UI-Serif");
	check(view, @"generic names work without quotes",
	      @"getComputedStyle(document.body).fontFamily"
	       ".includes('\"No Such Font\", UI-Serif, ')");

	/* as with Restore Defaults while a field has the keyboard */
	[window makeFirstResponder:font_row(list, 0).arrangedSubviews[0]];
	[defaults removeObjectForKey:BodyFontsKey];
	expect("list shows GitHub's fonts again",
	       [font_rows(list) isEqual:@"-"]);
	[window makeFirstResponder:nil];
	expect("old fonts are not saved again",
	       ![[defaults arrayForKey:BodyFontsKey] count]);
	check(view, @"page uses GitHub's font again",
	      @"!document.body.style.fontFamily");
}

static void test_width_setting(WKWebView *view)
{
	NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
	NSView *content = [SettingsController new].window.contentView;
	NSSlider *slider = find_view(content, NSSlider.class);
	NSTextField *field = slider.superview.subviews.lastObject;

	expect("default width", [field.stringValue isEqual:@"980"]);
	slider.doubleValue = 700.4;
	[slider sendAction:slider.action to:slider.target];
	expect("field follows the slider", [field.stringValue isEqual:@"700"]);

	/* more than the slider can show must not be cut back to its end */
	[defaults setDouble:2000 forKey:MaxWidthKey];
	expect("slider stops at its end", slider.doubleValue == 1600);
	expect("field shows more", [field.stringValue isEqual:@"2000"]);
	check(view, @"page uses the width",
	      @"document.body.style.maxWidth === '2000px'");
}

static void test_settings(WKWebView *view)
{
	NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;

	check(view, @"default size",
	      @"getComputedStyle(document.body).fontSize === '16px'");

	[defaults setObject:@[@"Odd \"Name\"", @"Georgia"] forKey:BodyFontsKey];
	[defaults setObject:@[@"Menlo"] forKey:CodeFontsKey];
	[SettingsController changeFontSizeBy:4];
	check(view, @"changed size",
	      @"getComputedStyle(document.body).fontSize === '20px'");
	check(view, @"changed body font",
	      @"getComputedStyle(document.body).fontFamily"
	       ".startsWith('\"Odd \\\\\"Name')");
	check(view, @"changed code font",
	      @"getComputedStyle(document.querySelector('code')).fontFamily"
	       ".startsWith('Menlo')");
	[SettingsController changeFontSizeBy:1000];
	check(view, @"size limit",
	      @"getComputedStyle(document.body).fontSize === '48px'");
}

static void test_links(WKWebView *view, NSURL *other)
{
	NSDocumentController *documents =
		NSDocumentController.sharedDocumentController;

	check(view, @"links shown", @"document.getElementById('jump')");
	is_true(view, @"document.getElementById('jump').click()");
	check(view, @"link inside the document", @"scrollY > 0");
	is_true(view, @"document.getElementById('other').click()");
	if (!wait_until(^{
		    return (BOOL)([documents documentForURL:other] != nil);
	    })) {
		fprintf(stderr, "FAIL: link to another document\n");
		failures++;
	}
	check(view, @"view stays on its document",
	      @"document.getElementById('jump')");
}

static NSError *prepare_preview(PreviewController *preview, NSURL *url)
{
	__block NSError *failure;
	__block BOOL finished = NO;

	[preview preparePreviewOfFileAtURL:url
			 completionHandler:^(NSError *error) {
				 failure = error;
				 finished = YES;
			 }];
	expect("preview finishes", wait_until(^{
		       return finished;
	       }));
	return failure;
}

static void test_preview(NSURL *url)
{
	PreviewController *preview = [PreviewController new];
	NSURL *missing = [url URLByAppendingPathExtension:@"missing"];

	/* Finder gives a file reference URL, which has no path. */
	expect("preview of a file",
	       !prepare_preview(preview, url.fileReferenceURL));
	/* Not check(), which waits: Quick Look shows the view at this point. */
	expect("preview is complete when it appears",
	       is_true((WKWebView *)preview.view,
		       @"document.querySelector('h1')"));
	check((WKWebView *)preview.view, @"image next to the previewed file",
	      @"document.getElementById('near').naturalWidth === 1");
	expect("preview reports once",
	       !((MarkdownView *)preview.view).onRender);
	expect("preview of a missing file",
	       prepare_preview([PreviewController new], missing) != nil);
}

static void run_tests(void)
{
	static NSString *const pixel =
		@"iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk"
		 "YPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==";
	static NSString *const sample =
		@"# 中文 Title_a-b!\n\n# 中文 Title_a-b!\n\n"
		 "> [!WARNING]\n> Careful\n\n> [!NOTE] same line\n\n"
		 "- [x] a\n- [ ] b\n\n```c\nint x; /* "
		 "wide wide wide wide wide wide wide wide wide wide wide wide "
		 "wide wide wide wide wide wide wide wide wide wide wide wide "
		 "wide wide wide wide wide wide wide wide wide wide wide wide "
		 "*/\n```\n\n```\nint x;\n```\n\n"
		 "<img id=near src=\"a%20b.png\" "
		 "onload=\"document.documentElement.dataset.ran=1\">\n"
		 "<img id=up src=\"../up.png\">\n\n"
		 "<pre>; <i>man</i></pre>\n\n"
		 "Math $x^2$ and $`F_{X}`$.\n\n"
		 "Not a$x$b, $5 and $6, [$y$](#) or `$z$`.\n\n"
		 "$$\n\\frac{1}{2}\n$$\n\n"
		 "```math\n\\begin{array}{ll} a & bb \\\\ ccc & d \\end{array}\n```\n\n"
		 "Bad $\\frac{1}{$ here\n\n";
	static NSString *const links =
		@"<a id=jump href=\"#end\">jump</a> "
		 "<a id=other href=\"other%20one.md\">other</a> `code`\n\n";
	NSFileManager *files = NSFileManager.defaultManager;
	NSURL *root = [[files.temporaryDirectory
		URLByAppendingPathComponent:NSUUID.UUID.UUIDString]
		URLByResolvingSymlinksInPath];
	NSURL *folder = [root URLByAppendingPathComponent:@"docs"];
	NSURL *first = [folder URLByAppendingPathComponent:@"first file.md"];
	NSURL *second = [folder URLByAppendingPathComponent:@"second.md"];
	NSURL *other = [folder URLByAppendingPathComponent:@"other one.md"];
	NSData *image = [[NSData alloc] initWithBase64EncodedString:pixel
							    options:0];
	NSString *tall = [@"" stringByPaddingToLength:4000
					   withString:@"line\n\n"
				      startingAtIndex:0];
	WKWebView *view, *first_view;

	[files createDirectoryAtURL:folder
		withIntermediateDirectories:YES
				 attributes:nil
				      error:NULL];
	[image writeToURL:[folder URLByAppendingPathComponent:@"a b.png"]
		atomically:NO];
	[image writeToURL:[root URLByAppendingPathComponent:@"up.png"]
		atomically:NO];
	write_text(sample, first, NO);
	write_text([NSString stringWithFormat:@"%@%@\n\n# End\n", links, tall],
		   second, NO);
	write_text(@"# Other\n", other, NO);

	view = open_document(first);
	test_rendering(view);
	test_reload(view, first);
	/* A reload loop only starts after a first real change. */
	write_text(sample, first, NO);
	test_idle(view);
	test_copy_button(view);
	test_pdf(view, first);
	test_html(first);
	test_edit_menu();
	test_shortcuts();
	test_open_recent();
	test_custom_shortcuts();
	test_find(view);
	first_view = view;
	view = open_document(second);
	test_find_far(view);
	test_panels(first_view, view, folder);
	test_links(view, other);
	test_title_bar(view);
	test_font_list(view);
	test_width_setting(view);
	test_settings(view);
	test_preview(first);

	[files removeItemAtURL:root error:NULL];
}

int main(void)
{
	@autoreleasepool {
		NSString *domain = NSBundle.mainBundle.bundleIdentifier;
		NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
		AppDelegate *delegate = [AppDelegate new];

		[defaults removePersistentDomainForName:domain];
		NSApplication.sharedApplication.activationPolicy =
			NSApplicationActivationPolicyProhibited;
		[delegate applicationWillFinishLaunching:
				  [NSNotification notificationWithName:@""
								object:nil]];
		/*
		 * Start from a timer, not the main queue: the main queue does
		 * not run nested, so WebKit could never answer the tests.
		 */
		[NSTimer
			scheduledTimerWithTimeInterval:0
					       repeats:NO
						 block:^(NSTimer *timer) {
							 (void)timer;
							 run_tests();
							 [defaults
								 removePersistentDomainForName:
									 domain];
							 if (!failures)
								 puts("app: ok");
							 exit(failures != 0);
						 }];
		alarm(60);
		[NSApp run];
	}
}
