#import "AppDelegate.h"

#import "Panels.h"
#import "Settings.h"
#import "Shortcut.h"

@implementation AppDelegate {
	SettingsController *_settings;
	WindowListPanel *_windowList;
	FileTreePanel *_fileTree;
	NSMenuItem *_windowListItem;
	NSMenuItem *_fileTreeItem;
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

static void add_find_item(NSMenu *menu, NSString *title, NSString *key,
			  NSTextFinderAction action)
{
	[menu addItemWithTitle:title
			action:@selector(performTextFinderAction:)
		 keyEquivalent:key]
		.tag = action;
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

	/* Documents are read-only, but text fields need the editing items. */
	menu = add_menu(@"Edit");
	[menu addItemWithTitle:@"Undo"
			action:@selector(undo:)
		 keyEquivalent:@"z"];
	[menu addItemWithTitle:@"Redo"
			action:@selector(redo:)
		 keyEquivalent:@"Z"];
	add_separator(menu);
	[menu addItemWithTitle:@"Cut"
			action:@selector(cut:)
		 keyEquivalent:@"x"];
	[menu addItemWithTitle:@"Copy"
			action:@selector(copy:)
		 keyEquivalent:@"c"];
	[menu addItemWithTitle:@"Paste"
			action:@selector(paste:)
		 keyEquivalent:@"v"];
	[menu addItemWithTitle:@"Select All"
			action:@selector(selectAll:)
		 keyEquivalent:@"a"];
	add_separator(menu);
	add_find_item(menu, @"Find…", @"f",
		      NSTextFinderActionShowFindInterface);
	add_find_item(menu, @"Find Next", @"g", NSTextFinderActionNextMatch);
	add_find_item(menu, @"Find Previous", @"G",
		      NSTextFinderActionPreviousMatch);
	add_find_item(menu, @"Use Selection for Find", @"e",
		      NSTextFinderActionSetSearchString);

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
	add_separator(menu);
	_windowListItem = [menu addItemWithTitle:@"Window List"
					  action:@selector(toggleWindowList:)
				   keyEquivalent:@""];
	_fileTreeItem = [menu addItemWithTitle:@"File Tree"
					action:@selector(toggleFileTree:)
				 keyEquivalent:@""];
	NSApp.windowsMenu = menu;
}

- (void)applicationWillFinishLaunching:(NSNotification *)notification
{
	(void)notification;
	[SettingsController registerDefaults];
	[self buildMenu];
	[self applyShortcuts];
	[NSNotificationCenter.defaultCenter
		addObserver:self
		   selector:@selector(applyShortcuts)
		       name:NSUserDefaultsDidChangeNotification
		     object:nil];
}

- (void)applyShortcuts
{
	NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;

	set_shortcut(_windowListItem,
		     [defaults stringForKey:WindowListShortcutKey]);
	set_shortcut(_fileTreeItem,
		     [defaults stringForKey:FileTreeShortcutKey]);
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

- (void)toggleWindowList:(id)sender
{
	(void)sender;
	if (!_windowList)
		_windowList = [WindowListPanel new];
	[_windowList toggle];
}

- (void)toggleFileTree:(id)sender
{
	(void)sender;
	if (!_fileTree)
		_fileTree = [FileTreePanel new];
	[_fileTree toggle];
}

- (BOOL)validateMenuItem:(NSMenuItem *)item
{
	if (item.action == @selector(toggleWindowList:))
		item.state = _windowList.visible;
	else if (item.action == @selector(toggleFileTree:))
		item.state = _fileTree.visible;
	return YES;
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
