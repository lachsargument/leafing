/*
 * End-to-end check: opens real files through NSDocumentController and looks
 * at the page that results.
 */
#import <Cocoa/Cocoa.h>
#import <WebKit/WebKit.h>
#include <unistd.h>

#import "AppDelegate.h"
#import "Settings.h"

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
	return (WKWebView *)
		opened.windowControllers.firstObject.window.contentView;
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

static void check_font_popups(NSView *view)
{
	for (NSView *child in view.subviews)
		check_font_popups(child);
	if (![view isKindOfClass:NSPopUpButton.class])
		return;
	if (![((NSPopUpButton *)view).titleOfSelectedItem
		    isEqualToString:@"GitHub Default"]) {
		fprintf(stderr, "FAIL: font popup shows no default\n");
		failures++;
	}
}

static void test_settings(WKWebView *view)
{
	NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;

	check(view, @"default size",
	      @"getComputedStyle(document.body).fontSize === '16px'");
	check_font_popups([SettingsController new].window.contentView);
	[defaults setObject:@"Odd \"Name\"" forKey:BodyFontKey];
	[defaults setObject:@"Menlo" forKey:CodeFontKey];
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
		 "<img id=up src=\"../up.png\">\n\n";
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
	WKWebView *view;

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
	view = open_document(second);
	test_links(view, other);
	test_settings(view);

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
