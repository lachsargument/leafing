#import "AppDelegate.h"

#import "Settings.h"

@implementation AppDelegate {
	SettingsController *_settings;
}

/*
 * The menu is built in code because compiling a nib needs the full Xcode,
 * and the app must build with only the Command Line Tools.
 */
static NSMenu *add_menu(NSString *title)
{
	NSMenuItem *item = [NSMenuItem new];

	item.submenu = [[NSMenu alloc] initWithTitle:title];
	[NSApp.mainMenu addItem:item];
	return item.submenu;
}

static void add_separator(NSMenu *menu)
{
	[menu addItem:NSMenuItem.separatorItem];
}

- (void)buildMenu
{
	NSMenu *menu, *recent;

	NSApp.mainMenu = [NSMenu new];

	menu = add_menu(@"Leafing");
	[menu addItemWithTitle:@"About Leafing"
			action:@selector(orderFrontStandardAboutPanel:)
		 keyEquivalent:@""];
	add_separator(menu);
	[menu addItemWithTitle:@"Settings…"
			action:@selector(showSettings:)
		 keyEquivalent:@","];
	add_separator(menu);
	[menu addItemWithTitle:@"Hide Leafing"
			action:@selector(hide:)
		 keyEquivalent:@"h"];
	[menu addItemWithTitle:@"Hide Others"
			action:@selector(hideOtherApplications:)
		 keyEquivalent:@"h"]
		.keyEquivalentModifierMask = NSEventModifierFlagCommand |
					     NSEventModifierFlagOption;
	[menu addItemWithTitle:@"Show All"
			action:@selector(unhideAllApplications:)
		 keyEquivalent:@""];
	add_separator(menu);
	[menu addItemWithTitle:@"Quit Leafing"
			action:@selector(terminate:)
		 keyEquivalent:@"q"];

	menu = add_menu(@"File");
	[menu addItemWithTitle:@"Open…"
			action:@selector(openDocument:)
		 keyEquivalent:@"o"];
	/* AppKit fills the menu that holds a clearRecentDocuments: item. */
	recent = [[NSMenu alloc] initWithTitle:@"Open Recent"];
	[recent addItemWithTitle:@"Clear Menu"
			  action:@selector(clearRecentDocuments:)
		   keyEquivalent:@""];
	[menu addItemWithTitle:recent.title action:NULL keyEquivalent:@""]
		.submenu = recent;
	add_separator(menu);
	[menu addItemWithTitle:@"Close"
			action:@selector(performClose:)
		 keyEquivalent:@"w"];

	menu = add_menu(@"Edit");
	[menu addItemWithTitle:@"Copy"
			action:@selector(copy:)
		 keyEquivalent:@"c"];
	[menu addItemWithTitle:@"Select All"
			action:@selector(selectAll:)
		 keyEquivalent:@"a"];

	menu = add_menu(@"View");
	[menu addItemWithTitle:@"Actual Size"
			action:@selector(resetTextSize:)
		 keyEquivalent:@"0"];
	[menu addItemWithTitle:@"Zoom In"
			action:@selector(enlargeText:)
		 keyEquivalent:@"+"];
	[menu addItemWithTitle:@"Zoom Out"
			action:@selector(shrinkText:)
		 keyEquivalent:@"-"];
	add_separator(menu);
	[menu addItemWithTitle:@"Enter Full Screen"
			action:@selector(toggleFullScreen:)
		 keyEquivalent:@"f"]
		.keyEquivalentModifierMask = NSEventModifierFlagCommand |
					     NSEventModifierFlagControl;

	menu = add_menu(@"Window");
	[menu addItemWithTitle:@"Minimize"
			action:@selector(performMiniaturize:)
		 keyEquivalent:@"m"];
	[menu addItemWithTitle:@"Zoom"
			action:@selector(performZoom:)
		 keyEquivalent:@""];
	NSApp.windowsMenu = menu;
}

- (void)applicationWillFinishLaunching:(NSNotification *)notification
{
	(void)notification;
	[SettingsController registerDefaults];
	[self buildMenu];
}

/* There are no new documents to create, so offer to open one instead. */
- (BOOL)applicationOpenUntitledFile:(NSApplication *)app
{
	(void)app;
	[NSDocumentController.sharedDocumentController openDocument:nil];
	return YES;
}

- (BOOL)applicationSupportsSecureRestorableState:(NSApplication *)app
{
	(void)app;
	return YES;
}

- (void)showSettings:(id)sender
{
	if (!_settings)
		_settings = [SettingsController new];
	[_settings showWindow:sender];
}

- (void)enlargeText:(id)sender
{
	(void)sender;
	[SettingsController changeFontSizeBy:1];
}

- (void)shrinkText:(id)sender
{
	(void)sender;
	[SettingsController changeFontSizeBy:-1];
}

- (void)resetTextSize:(id)sender
{
	(void)sender;
	[NSUserDefaults.standardUserDefaults removeObjectForKey:FontSizeKey];
}

@end
