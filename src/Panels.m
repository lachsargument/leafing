#import "Panels.h"

#import "Document.h"

@implementation SidePanel

/* Place the panel below the top left corner of the screen by default. */
- (instancetype)initWithTitle:(NSString *)title
			 view:(NSView *)view
			  top:(CGFloat)top
		       height:(CGFloat)height
{
	NSRect screen = NSScreen.mainScreen.visibleFrame;
	NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
	NSWindowStyleMask style =
		NSWindowStyleMaskTitled | NSWindowStyleMaskClosable |
		NSWindowStyleMaskResizable | NSWindowStyleMaskUtilityWindow;

	self = [super initWithContentRect:NSMakeRect(0, 0, 280, height)
				styleMask:style
				  backing:NSBackingStoreBuffered
				    defer:YES];
	if (!self)
		return nil;

	self.title = title;
	self.contentView = view;
	self.releasedWhenClosed = NO;
	self.floatingPanel = YES;
	self.becomesKeyOnlyIfNeeded = YES;
	self.collectionBehavior = NSWindowCollectionBehaviorFullScreenAuxiliary;
	[self setFrameTopLeftPoint:NSMakePoint(NSMinX(screen) + 16,
					       NSMaxY(screen) - top)];
	[self setFrameAutosaveName:title];

	/*
	 * Other programs can only change the folder while this one is in the
	 * background, so activation is when the tree needs a fresh look.
	 */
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
		[self updateForDocument:NSApp.mainWindow.windowController
						.document];
	});
}

- (void)updateForDocument:(NSDocument *)document
{
	(void)document;
}

@end

static NSScrollView *scrolling(NSTableView *table)
{
	NSScrollView *scroll = [NSScrollView new];

	[table addTableColumn:[[NSTableColumn alloc] initWithIdentifier:@""]];
	table.headerView = nil;
	table.usesAutomaticRowHeights = NO;
	table.rowHeight = 22;
	/* The automatic style loses its margins once the list can scroll. */
	table.style = NSTableViewStyleInset;
	scroll.documentView = table;
	scroll.hasVerticalScroller = YES;
	/* keep the last row clear of the rounded window corners */
	scroll.automaticallyAdjustsContentInsets = NO;
	scroll.contentInsets = NSEdgeInsetsMake(0, 0, 10, 0);
	return scroll;
}

/* A square icon that gets a gray fill below the pointer, as in Xcode. */
static NSButton *icon_button(NSString *symbol, NSString *title, id target,
			     SEL action)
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

/* A row with a button that shows only while the pointer is over the row. */
@interface HoverCell : NSTableCellView
@property NSView *button;
@end

@implementation HoverCell

- (instancetype)initWithFrame:(NSRect)frame
{
	self = [super initWithFrame:frame];
	if (!self)
		return nil;
	/* Always active, because the panel rarely has the keyboard. */
	[self addTrackingArea:
			[[NSTrackingArea alloc]
				initWithRect:NSZeroRect
				     options:NSTrackingMouseEnteredAndExited |
					     NSTrackingActiveAlways |
					     NSTrackingInVisibleRect
				       owner:self
				    userInfo:nil]];
	return self;
}

/*
 * Closing a document moves the next row below a pointer that did not move,
 * which sends no event, so look where the pointer is.
 */
- (void)updateTrackingAreas
{
	NSPoint pointer = self.window.mouseLocationOutsideOfEventStream;

	[super updateTrackingAreas];
	[self showButton:NSPointInRect([self convertPoint:pointer fromView:nil],
				       self.bounds)];
}

- (void)mouseEntered:(NSEvent *)event
{
	(void)event;
	[self showButton:YES];
}

- (void)mouseExited:(NSEvent *)event
{
	(void)event;
	[self showButton:NO];
}

- (void)showButton:(BOOL)shown
{
	/* Unlike a hidden view, a clear one stays available to VoiceOver. */
	self.button.alphaValue = shown;
}

@end

/*
 * Projects are full of files named README.md, so lists that mix folders show
 * the folder in gray after the name.
 */
static NSTableCellView *file_cell(NSURL *url, BOOL with_folder, NSView *button)
{
	HoverCell *cell = [HoverCell new];
	NSImageView *icon =
		[NSImageView imageViewWithImage:[NSWorkspace.sharedWorkspace
							iconForFile:url.path]];
	NSTextField *label =
		[NSTextField labelWithString:url.lastPathComponent];
	NSStackView *stack = [NSStackView stackViewWithViews:@[icon, label]];

	label.lineBreakMode = NSLineBreakByTruncatingMiddle;
	[label setContentCompressionResistancePriority:2
					forOrientation:
						NSLayoutConstraintOrientationHorizontal];
	if (with_folder) {
		NSURL *folder = url.URLByDeletingLastPathComponent;
		NSTextField *gray =
			[NSTextField labelWithString:folder.lastPathComponent];

		gray.textColor = NSColor.secondaryLabelColor;
		gray.lineBreakMode = NSLineBreakByTruncatingTail;
		[gray setContentCompressionResistancePriority:1
					       forOrientation:
						       NSLayoutConstraintOrientationHorizontal];
		[stack addArrangedSubview:gray];
	}
	[icon.widthAnchor constraintEqualToConstant:16].active = YES;
	[icon.heightAnchor constraintEqualToConstant:16].active = YES;
	stack.spacing = 6;
	if (button)
		[stack addView:button inGravity:NSStackViewGravityTrailing];
	cell.button = button;
	stack.translatesAutoresizingMaskIntoConstraints = NO;
	/* The outlets let the selected row recolor its text. */
	cell.textField = label;
	cell.imageView = icon;
	cell.toolTip = url.path;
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

@interface WindowListPanel () <NSTableViewDataSource, NSTableViewDelegate>
@end

@implementation WindowListPanel {
	NSTableView *_table;
	NSArray<NSDocument *> *_documents;
}

- (instancetype)init
{
	NSTableView *table = [NSTableView new];

	self = [super initWithTitle:@"Window List"
			       view:scrolling(table)
				top:16
			     height:200];
	if (!self)
		return nil;
	_table = table;
	table.dataSource = self;
	table.delegate = self;
	table.target = self;
	table.action = @selector(showClicked);
	return self;
}

- (void)updateForDocument:(NSDocument *)document
{
	NSUInteger row;

	_documents = NSDocumentController.sharedDocumentController.documents;
	[_table reloadData];
	row = document ? [_documents indexOfObject:document] : NSNotFound;
	if (row != NSNotFound)
		[_table selectRowIndexes:[NSIndexSet indexSetWithIndex:row]
			byExtendingSelection:NO];
}

- (void)showClicked
{
	if (_table.clickedRow >= 0)
		[_documents[_table.clickedRow] showWindows];
}

- (void)closeClicked:(NSButton *)button
{
	NSInteger row = [_table rowForView:button];

	if (row >= 0)
		[_documents[row] close];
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

	(void)table;
	(void)column;
	return file_cell(url, YES,
			 icon_button(@"xmark", @"Close", self,
				     @selector(closeClicked:)));
}

@end

@interface FileNode : NSObject
@property (readonly) NSURL *url;
@property (readonly) BOOL folder;
@property (readonly, nonatomic) NSArray<FileNode *> *children;
/* for filter results: the path below the root of the tree */
@property NSString *relativePath;
@end

@implementation FileNode

@synthesize children = _children;

static BOOL is_markdown(NSURL *url)
{
	NSArray *types =
		NSBundle.mainBundle.infoDictionary[@"CFBundleDocumentTypes"];
	NSArray *extensions = types.firstObject[@"CFBundleTypeExtensions"];

	return [extensions containsObject:url.pathExtension.lowercaseString];
}

- (instancetype)initWithURL:(NSURL *)url folder:(BOOL)folder
{
	self = [super init];
	if (self) {
		_url = url;
		_folder = folder;
	}
	return self;
}

/* Folders are read when they are first shown, as trees can be huge. */
- (NSArray<FileNode *> *)children
{
	if (!_children && _folder)
		[self reload];
	return _children;
}

- (FileNode *)childNamed:(NSString *)name
{
	for (FileNode *child in self.children)
		/* unlike isEqual:, this ignores Unicode normalization */
		if ([child.url.lastPathComponent compare:name] == NSOrderedSame)
			return child;
	return nil;
}

/* Nodes are reused because the outline view tracks expansion by object. */
- (void)reload
{
	NSArray *keys = @[NSURLIsDirectoryKey, NSURLIsPackageKey];
	NSArray *urls = [NSFileManager.defaultManager
		  contentsOfDirectoryAtURL:_url
		includingPropertiesForKeys:keys
				   options:NSDirectoryEnumerationSkipsHiddenFiles
				     error:NULL];
	NSMutableDictionary *known = [NSMutableDictionary new];
	NSMutableArray *children = [NSMutableArray new];

	for (FileNode *child in _children)
		known[child.url.lastPathComponent] = child;
	for (NSURL *url in urls) {
		NSDictionary *info = [url resourceValuesForKeys:keys
							  error:NULL];
		BOOL folder = [info[NSURLIsDirectoryKey] boolValue] &&
			      ![info[NSURLIsPackageKey] boolValue];
		FileNode *child = known[url.lastPathComponent];

		if (!folder && !is_markdown(url))
			continue;
		if (!child || child.folder != folder)
			child = [[FileNode alloc] initWithURL:url
						       folder:folder];
		else if (child->_children)
			[child reload];
		[children addObject:child];
	}
	[children sortUsingComparator:^(FileNode *a, FileNode *b) {
		if (a.folder != b.folder)
			return a.folder ? NSOrderedAscending :
					  NSOrderedDescending;
		return [a.url.lastPathComponent
			localizedStandardCompare:b.url.lastPathComponent];
	}];
	_children = children;
}

@end

@interface FileTreePanel () <NSOutlineViewDataSource, NSOutlineViewDelegate>
@end

@implementation FileTreePanel {
	NSPopUpButton *_folders;
	NSOutlineView *_outline;
	NSSearchField *_filter;
	FileNode *_root;
	/* the front document, or the last one while there is none */
	NSURL *_file;
	/* what the filter found, or nil without a filter */
	NSArray<FileNode *> *_matches;
	/* counts filter runs, so that outdated ones can stop */
	_Atomic NSUInteger _run;
}

- (instancetype)init
{
	NSPopUpButton *folders = [NSPopUpButton new];
	NSOutlineView *outline = [NSOutlineView new];
	NSScrollView *scroll = scrolling(outline);
	NSSearchField *filter = [NSSearchField new];
	NSButton *current = icon_button(@"scope", @"Show Current Document",
					self, @selector(showCurrent));
	/* only the bars get margins, so that the tree reaches the edges */
	NSStackView *top = [NSStackView stackViewWithViews:@[folders]];
	NSStackView *bottom =
		[NSStackView stackViewWithViews:@[filter, current]];
	NSStackView *stack =
		[NSStackView stackViewWithViews:@[top, scroll, bottom]];

	stack.orientation = NSUserInterfaceLayoutOrientationVertical;
	stack.alignment = NSLayoutAttributeWidth;
	stack.spacing = 0;
	top.edgeInsets = NSEdgeInsetsMake(8, 10, 8, 10);
	bottom.edgeInsets = NSEdgeInsetsMake(8, 10, 8, 10);
	filter.placeholderString = @"Filter";
	[folders setContentHuggingPriority:1
			    forOrientation:
				    NSLayoutConstraintOrientationHorizontal];
	[folders
		setContentCompressionResistancePriority:1
					 forOrientation:
						 NSLayoutConstraintOrientationHorizontal];

	self = [super initWithTitle:@"File Tree" view:stack top:256 height:480];
	if (!self)
		return nil;
	_folders = folders;
	folders.target = self;
	folders.action = @selector(folderChosen);
	_filter = filter;
	filter.target = self;
	filter.action = @selector(applyFilter);
	_outline = outline;
	outline.outlineTableColumn = outline.tableColumns.firstObject;
	outline.dataSource = self;
	outline.delegate = self;
	outline.target = self;
	outline.doubleAction = @selector(openClicked);
	return self;
}

static BOOL contains(NSURL *folder, NSURL *file)
{
	NSArray *outer = folder.pathComponents;
	NSArray *inner = file.pathComponents;

	return outer && outer.count < inner.count &&
	       [[inner subarrayWithRange:NSMakeRange(0, outer.count)]
		       isEqualToArray:outer];
}

- (void)setRoot:(NSURL *)url
{
	_root = [[FileNode alloc] initWithURL:url folder:YES];
	[_outline reloadData];
	[self applyFilter];

	/* List the folder and everything above it, as Finder titles do. */
	[_folders removeAllItems];
	for (;;) {
		NSImage *icon =
			[NSWorkspace.sharedWorkspace iconForFile:url.path];
		NSString *name = [NSFileManager.defaultManager
			displayNameAtPath:url.path];
		NSMenuItem *item = [[NSMenuItem alloc] initWithTitle:name
							      action:NULL
						       keyEquivalent:@""];

		icon.size = NSMakeSize(16, 16);
		item.image = icon;
		item.representedObject = url;
		[_folders.menu addItem:item];
		if (url.pathComponents.count <= 1)
			break;
		url = url.URLByDeletingLastPathComponent;
	}
	[_folders selectItemAtIndex:0];
}

- (void)updateForDocument:(NSDocument *)document
{
	NSURL *file = document.fileURL;

	/*
	 * Follow the document only when it changes. Otherwise every switch
	 * between programs would leave the folder the user went to and open
	 * the ones they closed.
	 */
	if (file && ![file isEqual:_file]) {
		_file = file;
		if (!contains(_root.url, file))
			[self setRoot:file.URLByDeletingLastPathComponent];
		[_root reload];
		[_outline reloadData];
		[self revealFile];
	} else {
		[_root reload];
		[_outline reloadData];
		[self selectFileExpanding:NO];
	}
	[self applyFilter];
}

- (void)revealFile
{
	[self selectFileExpanding:YES];
}

- (void)selectFileExpanding:(BOOL)expand
{
	NSArray *names = _file.pathComponents;
	FileNode *node = _root;
	NSUInteger i;
	NSInteger row;

	[_outline deselectAll:nil];
	if (_matches || !contains(_root.url, _file))
		return;
	for (i = _root.url.pathComponents.count; i < names.count; i++) {
		node = [node childNamed:names[i]];
		if (expand && node.folder)
			[_outline expandItem:node];
	}
	row = [_outline rowForItem:node];
	if (!node || row < 0)
		return;
	[_outline selectRowIndexes:[NSIndexSet indexSetWithIndex:row]
		byExtendingSelection:NO];
	if (expand)
		[_outline scrollRowToVisible:row];
}

- (void)showCurrent
{
	_filter.stringValue = @"";
	[self applyFilter];
	if (_file && !contains(_root.url, _file))
		[self setRoot:_file.URLByDeletingLastPathComponent];
	[self revealFile];
}

static FileNode *match_node(NSURL *url, NSUInteger depth)
{
	FileNode *node = [[FileNode alloc] initWithURL:url folder:NO];
	NSArray *names = url.pathComponents;
	NSRange below = NSMakeRange(names.count - depth, depth);

	/*
	 * Count from the end, as the start can differ from the root: the
	 * enumerator resolves symbolic links such as /var.
	 */
	node.relativePath =
		[[names subarrayWithRange:below] componentsJoinedByString:@"/"];
	return node;
}

/* Search all folders below the root, which may take a while, off main. */
- (void)applyFilter
{
	const NSUInteger limit = 500;
	NSString *text = _filter.stringValue;
	NSURL *root = _root.url;
	NSUInteger run = ++_run;

	if (!text.length || !root) {
		if (_matches) {
			_matches = nil;
			[_outline reloadData];
			[self revealFile];
		}
		return;
	}
	dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
		NSDirectoryEnumerator *urls = [NSFileManager.defaultManager
				   enumeratorAtURL:root
			includingPropertiesForKeys:nil
					   options:NSDirectoryEnumerationSkipsHiddenFiles |
						   NSDirectoryEnumerationSkipsPackageDescendants
				      errorHandler:nil];
		NSMutableArray *found = [NSMutableArray new];
		NSDate *shown = [NSDate date];

		for (NSURL *url in urls) {
			if (self->_run != run)
				return;
			if (is_markdown(url) &&
			    [url.lastPathComponent
				    localizedStandardContainsString:text])
				[found addObject:match_node(url, urls.level)];
			if (found.count >= limit)
				break;
			/* show what there is while a large tree is read */
			if (shown.timeIntervalSinceNow < -.5) {
				[self showMatches:found.copy ofRun:run];
				shown = [NSDate date];
			}
		}
		[self showMatches:found ofRun:run];
	});
}

- (void)showMatches:(NSArray<FileNode *> *)matches ofRun:(NSUInteger)run
{
	matches = [matches
		sortedArrayUsingComparator:^(FileNode *a, FileNode *b) {
			return [a.url.path localizedStandardCompare:b.url.path];
		}];
	dispatch_async(dispatch_get_main_queue(), ^{
		if (self->_run != run)
			return;
		self->_matches = matches;
		[self->_outline reloadData];
	});
}

- (void)folderChosen
{
	[self setRoot:_folders.selectedItem.representedObject];
	[self revealFile];
}

- (void)openClicked
{
	FileNode *node = [_outline itemAtRow:_outline.clickedRow];

	if (node)
		[self openNode:node];
}

/* Folders become the root, as in Finder. The triangles only expand them. */
- (void)openNode:(FileNode *)node
{
	if (node.folder) {
		[self setRoot:node.url];
		[self revealFile];
	} else {
		[Document openFile:node.url];
	}
}

- (NSArray<FileNode *> *)childrenOf:(FileNode *)node
{
	if (node)
		return node.children;
	return _matches ? _matches : _root.children;
}

- (NSInteger)outlineView:(NSOutlineView *)outline
	numberOfChildrenOfItem:(FileNode *)node
{
	(void)outline;
	return [self childrenOf:node].count;
}

- (id)outlineView:(NSOutlineView *)outline
	    child:(NSInteger)index
	   ofItem:(FileNode *)node
{
	(void)outline;
	return [self childrenOf:node][index];
}

- (BOOL)outlineView:(NSOutlineView *)outline isItemExpandable:(FileNode *)node
{
	(void)outline;
	return node.folder;
}

- (NSView *)outlineView:(NSOutlineView *)outline
	viewForTableColumn:(NSTableColumn *)column
		      item:(FileNode *)node
{
	NSTableCellView *cell = file_cell(node.url, _matches != nil, nil);

	(void)outline;
	(void)column;
	if (node.relativePath)
		cell.toolTip = node.relativePath;
	return cell;
}

@end
