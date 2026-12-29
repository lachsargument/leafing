#import "Panels.h"

NSButton *icon_button(NSString *symbol, NSString *title, id target, SEL action)
{
	NSButton *button = [NSButton
		buttonWithImage:[NSImage imageWithSystemSymbolName:symbol
					  accessibilityDescription:title]
			 target:target
			 action:action];

	button.bezelStyle = NSBezelStyleRecessed;
	button.showsBorderOnlyWhileMouseInside = YES;
	button.toolTip = title;
	/* This style pads its sides, which would shrink the icon in a square. */
	button.imageScaling = NSImageScaleNone;
	button.symbolConfiguration = [NSImageSymbolConfiguration
		configurationWithPointSize:11
				    weight:NSFontWeightMedium];
	/*
	 * The fill has a fixed height, so it is square only if the button
	 * keeps its own height next to taller views and the width gives in.
	 */
	[button setContentHuggingPriority:NSLayoutPriorityRequired
			   forOrientation:NSLayoutConstraintOrientationVertical];
	[button setContentCompressionResistancePriority:1
					 forOrientation:
						 NSLayoutConstraintOrientationHorizontal];
	[button.widthAnchor constraintEqualToAnchor:button.heightAnchor].active =
		YES;
	return button;
}

/* views side by side in the middle of the row */
static NSTableCellView *stack_cell(NSArray<NSView *> *views)
{
	NSTableCellView *cell = [NSTableCellView new];
	NSStackView *stack = [NSStackView stackViewWithViews:views];

	stack.spacing = 6;
	stack.translatesAutoresizingMaskIntoConstraints = NO;
	[cell addSubview:stack];
	[NSLayoutConstraint activateConstraints:@[
		[stack.leadingAnchor
			constraintEqualToAnchor:cell.leadingAnchor],
		[stack.trailingAnchor
			constraintEqualToAnchor:cell.trailingAnchor],
		[stack.centerYAnchor
			constraintEqualToAnchor:cell.centerYAnchor],
	]];
	return cell;
}

static NSTableCellView *name_cell(NSURL *url)
{
	NSImageView *icon =
		[NSImageView imageViewWithImage:[NSWorkspace.sharedWorkspace
							iconForFile:url.path]];
	NSTextField *name = [NSTextField labelWithString:url.lastPathComponent];
	NSTableCellView *cell = stack_cell(@[icon, name]);

	name.lineBreakMode = NSLineBreakByTruncatingMiddle;
	[icon.widthAnchor constraintEqualToConstant:16].active = YES;
	[icon.heightAnchor constraintEqualToConstant:16].active = YES;
	/* The outlets let the selected row recolor its text. */
	cell.textField = name;
	cell.imageView = icon;
	cell.toolTip = url.path;
	return cell;
}

/* Projects are full of files named README.md, which this tells apart. */
static NSTableCellView *folder_cell(NSURL *url)
{
	NSTextField *folder =
		[NSTextField labelWithString:url.URLByDeletingLastPathComponent
						     .lastPathComponent];
	NSTableCellView *cell = stack_cell(@[folder]);

	folder.lineBreakMode = NSLineBreakByTruncatingTail;
	folder.textColor = NSColor.secondaryLabelColor;
	cell.textField = folder;
	return cell;
}

static BOOL matches(NSDocument *document, NSString *text)
{
	NSURL *url = document.fileURL;

	return [url.lastPathComponent localizedStandardContainsString:text] ||
	       [url.URLByDeletingLastPathComponent.lastPathComponent
		       localizedStandardContainsString:text];
}

@interface WindowListPanel () <NSTableViewDataSource, NSTableViewDelegate>
@end

@implementation WindowListPanel {
	NSTableView *_table;
	NSSearchField *_search;
	NSButton *_reveal;
	NSButton *_close;
	NSArray<NSDocument *> *_documents;
}

- (instancetype)init
{
	NSRect screen = NSScreen.mainScreen.visibleFrame;
	NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
	NSTableView *table = [NSTableView new];
	NSScrollView *scroll = [NSScrollView new];
	NSSearchField *search = [NSSearchField new];
	NSButton *reveal = icon_button(@"folder", @"Show in Finder", nil,
				       @selector(revealSelected));
	NSButton *close =
		icon_button(@"xmark", @"Close", nil, @selector(closeSelected));
	NSStackView *bar =
		[NSStackView stackViewWithViews:@[reveal, close, search]];
	NSStackView *stack = [NSStackView stackViewWithViews:@[bar, scroll]];

	for (NSString *title in @[@"Name", @"Folder"]) {
		NSTableColumn *column =
			[[NSTableColumn alloc] initWithIdentifier:title];

		column.title = title;
		[table addTableColumn:column];
	}
	table.tableColumns.lastObject.width = 90;
	table.columnAutoresizingStyle =
		NSTableViewFirstColumnOnlyAutoresizingStyle;
	table.allowsMultipleSelection = YES;
	table.usesAutomaticRowHeights = NO;
	table.rowHeight = 22;
	/* rows from edge to edge in alternating colors, as in Finder */
	table.style = NSTableViewStyleFullWidth;
	table.usesAlternatingRowBackgroundColors = YES;
	scroll.documentView = table;
	scroll.hasVerticalScroller = YES;
	scroll.borderType = NSBezelBorder;
	/*
	 * Not in a toolbar: the system sets its margins, and they would not
	 * line up with the table's.
	 */
	for (NSControl *control in @[reveal, close, search])
		control.controlSize = NSControlSizeLarge;
	for (NSButton *button in @[reveal, close])
		button.symbolConfiguration = [NSImageSymbolConfiguration
			configurationWithPointSize:13
					    weight:NSFontWeightRegular];
	search.placeholderString = @"Search";
	stack.orientation = NSUserInterfaceLayoutOrientationVertical;
	stack.alignment = NSLayoutAttributeWidth;
	stack.edgeInsets = NSEdgeInsetsMake(10, 10, 10, 10);
	stack.spacing = 10;

	self = [super initWithContentRect:NSMakeRect(0, 0, 280, 240)
				styleMask:NSWindowStyleMaskTitled |
					  NSWindowStyleMaskClosable |
					  NSWindowStyleMaskResizable |
					  NSWindowStyleMaskUtilityWindow
				  backing:NSBackingStoreBuffered
				    defer:YES];
	if (!self)
		return nil;

	_table = table;
	_search = search;
	_reveal = reveal;
	_close = close;
	table.dataSource = self;
	table.delegate = self;
	table.target = self;
	table.action = @selector(showClicked);
	search.target = self;
	search.action = @selector(searchChanged);
	reveal.target = self;
	close.target = self;

	self.title = @"Window List";
	self.contentView = stack;
	self.releasedWhenClosed = NO;
	/*
	 * It floats and leaves the documents the keyboard, so that one click
	 * on a row is enough, even right after the last one.
	 */
	self.floatingPanel = YES;
	self.becomesKeyOnlyIfNeeded = YES;
	self.collectionBehavior = NSWindowCollectionBehaviorFullScreenAuxiliary;
	/* below the top left corner of the screen by default */
	[self setFrameTopLeftPoint:NSMakePoint(NSMinX(screen) + 16,
					       NSMaxY(screen) - 16)];
	[self setFrameAutosaveName:self.title];

	/* Other programs can rename the files while this one is not active. */
	for (NSNotificationName name in @[
		     NSWindowDidBecomeMainNotification,
		     NSWindowWillCloseNotification,
		     NSApplicationDidBecomeActiveNotification,
	     ])
		[center addObserver:self
			   selector:@selector(scheduleUpdate)
			       name:name
			     object:nil];
	return self;
}

- (void)toggle
{
	if (self.visible) {
		[self orderOut:nil];
		return;
	}
	[self orderFront:nil];
	[self scheduleUpdate];
}

- (void)scheduleUpdate
{
	/* A closing document is still listed until the close has finished. */
	dispatch_async(dispatch_get_main_queue(), ^{
		[self searchChanged];
	});
}

- (void)searchChanged
{
	[self updateForDocument:NSApp.mainWindow.windowController.document];
}

- (void)updateForDocument:(NSDocument *)document
{
	NSString *text = _search.stringValue;
	NSArray *all = NSDocumentController.sharedDocumentController.documents;
	NSUInteger row;

	_documents = all;
	if (text.length)
		_documents = [all
			filteredArrayUsingPredicate:
				[NSPredicate predicateWithBlock:^BOOL(
						     NSDocument *each,
						     NSDictionary *bindings) {
					(void)bindings;
					return matches(each, text);
				}]];
	[_table reloadData];
	/* The rows may be other documents now, so start from the front one. */
	row = document ? [_documents indexOfObject:document] : NSNotFound;
	[_table selectRowIndexes:row == NSNotFound ?
					 [NSIndexSet indexSet] :
					 [NSIndexSet indexSetWithIndex:row]
		byExtendingSelection:NO];
	/* A reload can drop selected rows without telling the delegate. */
	[self updateButtons];
}

- (void)showClicked
{
	NSEventModifierFlags more = NSEventModifierFlagCommand |
				    NSEventModifierFlagShift;

	/* These clicks pick more rows instead, as in Finder. */
	if (NSApp.currentEvent.modifierFlags & more)
		return;
	if (_table.clickedRow >= 0)
		[_documents[_table.clickedRow] showWindows];
}

- (NSArray<NSDocument *> *)selected
{
	return [_documents objectsAtIndexes:_table.selectedRowIndexes];
}

- (void)revealSelected
{
	[NSWorkspace.sharedWorkspace
		activateFileViewerSelectingURLs:[self.selected
							valueForKey:@"fileURL"]];
}

- (void)closeSelected
{
	for (NSDocument *document in self.selected)
		[document close];
}

- (void)updateButtons
{
	_reveal.enabled = _close.enabled = _table.numberOfSelectedRows > 0;
}

- (void)tableViewSelectionDidChange:(NSNotification *)notification
{
	(void)notification;
	[self updateButtons];
}

- (NSInteger)numberOfRowsInTableView:(NSTableView *)table
{
	(void)table;
	return _documents.count;
}

- (NSView *)tableView:(NSTableView *)table
	viewForTableColumn:(NSTableColumn *)column
		       row:(NSInteger)row
{
	NSURL *url = _documents[row].fileURL;

	if (column == table.tableColumns.firstObject)
		return name_cell(url);
	return folder_cell(url);
}

@end
