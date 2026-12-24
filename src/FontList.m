#import "FontList.h"

#import "Panels.h"

/*
 * Completes the whole text, not just its last word, as font names have
 * spaces in them.
 */
@interface NameEditor : NSTextView
@property (readonly) BOOL inserting;
@end

@implementation NameEditor

- (NSRange)rangeForUserCompletion
{
	return NSMakeRange(0, self.string.length);
}

/* Moving through the list puts each name in the field, which is no search. */
- (void)insertCompletion:(NSString *)word
	forPartialWordRange:(NSRange)range
		   movement:(NSInteger)movement
		    isFinal:(BOOL)final
{
	_inserting = YES;
	[super insertCompletion:word
		forPartialWordRange:range
			   movement:movement
			    isFinal:final];
	_inserting = NO;
}

@end

@interface NameCell : NSTextFieldCell
@end

@implementation NameCell

- (NSTextView *)fieldEditorForView:(NSView *)view
{
	static NameEditor *editor;

	(void)view;
	if (!editor) {
		editor = [NameEditor new];
		editor.fieldEditor = YES;
	}
	return editor;
}

@end

@interface NameField : NSTextField
@end

@implementation NameField

+ (Class)cellClass
{
	return NameCell.class;
}

@end

@interface FontList () <NSTextFieldDelegate>
@end

@implementation FontList {
	NSString *_key;
	NSStackView *_rows;
	NSTextField *_placeholder;
	/* set while rows are replaced, when their fields must not save */
	BOOL _rebuilding;
}

static NSString *title_of(NSString *family)
{
	return [NSFontManager.sharedFontManager localizedNameForFamily:family
								  face:nil];
}

/* Finds an installed family by its own or its localized name. */
static NSString *family_named(NSString *name)
{
	for (NSString *family in NSFontManager.sharedFontManager
		     .availableFontFamilies)
		if ([name localizedCaseInsensitiveCompare:family] ==
			    NSOrderedSame ||
		    [name localizedCaseInsensitiveCompare:title_of(family)] ==
			    NSOrderedSame)
			return family;
	return nil;
}

/*
 * Installed fonts by family and others as typed, once each. WebKit draws
 * fonts that AppKit does not list, such as Courier.
 */
static NSArray *saved_names(NSArray *names)
{
	NSMutableOrderedSet *fonts = [NSMutableOrderedSet new];

	for (NSString *name in names) {
		NSString *trimmed =
			[name stringByTrimmingCharactersInSet:
					NSCharacterSet.whitespaceCharacterSet];
		NSString *family = family_named(trimmed);

		if (trimmed.length)
			[fonts addObject:family ? family : trimmed];
	}
	return fonts.array;
}

- (instancetype)initWithDefaultsKey:(NSString *)key width:(CGFloat)width
{
	NSButton *add = [NSButton buttonWithTitle:@"Add"
					   target:self
					   action:@selector(add)];

	self = [super initWithFrame:NSZeroRect];
	if (!self)
		return nil;

	_key = key;
	_placeholder = [NSTextField labelWithString:@"GitHub Default"];
	_placeholder.textColor = NSColor.secondaryLabelColor;
	_rows = [NSStackView stackViewWithViews:@[]];
	_rows.orientation = NSUserInterfaceLayoutOrientationVertical;
	_rows.alignment = NSLayoutAttributeLeading;
	_rows.spacing = 6;
	_rows.toolTip = @"Fonts in order of preference. Each one fills in for "
			 "characters that the fonts before it lack.";
	/* the rows take the space that the Add button leaves */
	[add setContentHuggingPriority:NSLayoutPriorityRequired
			forOrientation:NSLayoutConstraintOrientationHorizontal];
	self.distribution = NSStackViewDistributionFill;
	[self addArrangedSubview:_rows];
	[self addArrangedSubview:add];
	self.alignment = NSLayoutAttributeFirstBaseline;
	[self.widthAnchor constraintEqualToConstant:width].active = YES;

	[NSNotificationCenter.defaultCenter
		addObserver:self
		   selector:@selector(showFonts)
		       name:NSUserDefaultsDidChangeNotification
		     object:nil];
	[self showNames:[self displayedFonts]];
	return self;
}

- (NSArray *)fonts
{
	NSArray *fonts = [NSUserDefaults.standardUserDefaults arrayForKey:_key];

	return fonts ? fonts : @[];
}

/* Installed fonts show their localized names, as the list does. */
- (NSArray *)displayedFonts
{
	NSMutableArray *names = [NSMutableArray new];

	for (NSString *font in self.fonts)
		[names addObject:family_named(font) ? title_of(font) : font];
	return names;
}

- (NSArray<NSTextField *> *)fields
{
	NSMutableArray *fields = [NSMutableArray new];

	for (NSStackView *row in _rows.arrangedSubviews)
		if (row != (id)_placeholder)
			[fields addObject:row.arrangedSubviews.firstObject];
	return fields;
}

/* the text of each row, typed or not yet saved */
- (NSArray<NSString *> *)names
{
	return [self.fields valueForKey:@"stringValue"];
}

- (NSStackView *)rowWithName:(NSString *)name
{
	NSTextField *field = [NameField new];
	NSStackView *row = [NSStackView stackViewWithViews:@[
		field,
		icon_button(@"chevron.up", @"Move Up", self,
			    @selector(moveUp:)),
		icon_button(@"xmark", @"Remove", self, @selector(remove:)),
	]];

	field.stringValue = name;
	field.delegate = self;
	row.spacing = 4;
	return row;
}

/* Replaces all rows. An empty list shows that GitHub's fonts apply. */
- (void)showNames:(NSArray *)names
{
	NSArray *rows = names.count ? @[] : @[_placeholder];

	for (NSString *name in names)
		rows = [rows arrayByAddingObject:[self rowWithName:name]];
	_rebuilding = YES;
	for (NSTextField *field in self.fields)
		if (field.currentEditor)
			[self.window makeFirstResponder:nil];
	for (NSView *row in _rows.arrangedSubviews)
		[row removeFromSuperview];
	_rebuilding = NO;

	for (NSStackView *row in rows) {
		[_rows addArrangedSubview:row];
		if (row != (id)_placeholder)
			[row.widthAnchor
				constraintEqualToAnchor:_rows.widthAnchor]
				.active = YES;
	}
	if (names.count)
		((NSButton *)((NSStackView *)rows[0]).arrangedSubviews[1])
			.enabled = NO;
}

- (void)save
{
	NSArray *fonts = saved_names(self.names);

	if (![fonts isEqual:self.fonts])
		[NSUserDefaults.standardUserDefaults setObject:fonts
							forKey:_key];
}

/*
 * Typing saves as it goes, so the two differ only if the setting was changed
 * elsewhere, as with Restore Defaults. Otherwise keep rows not saved yet.
 */
- (void)showFonts
{
	if (![saved_names(self.names) isEqual:self.fonts])
		[self showNames:[self displayedFonts]];
}

- (NSUInteger)rowOf:(NSView *)view
{
	return [_rows.arrangedSubviews indexOfObject:view.superview];
}

- (void)add
{
	NSArray *names = self.names;

	/* one empty row is enough */
	if (!names.count || saved_names(@[names.lastObject]).count)
		[self showNames:[names arrayByAddingObject:@""]];
	[self.window makeFirstResponder:self.fields.lastObject];
}

- (void)moveUp:(NSButton *)button
{
	NSMutableArray *names = [self.names mutableCopy];
	NSUInteger row = [self rowOf:button];

	[names exchangeObjectAtIndex:row withObjectAtIndex:row - 1];
	[self showNames:names];
	[self save];
}

- (void)remove:(NSButton *)button
{
	NSMutableArray *names = [self.names mutableCopy];

	[names removeObjectAtIndex:[self rowOf:button]];
	[self showNames:names];
	[self save];
}

- (void)controlTextDidChange:(NSNotification *)notification
{
	NameEditor *editor = notification.userInfo[@"NSFieldEditor"];

	if (_rebuilding)
		return;
	[self save];
	/* search as one types; no name is filled in, so deleting stays easy */
	if (!editor.inserting)
		[editor complete:nil];
}

- (void)controlTextDidEndEditing:(NSNotification *)notification
{
	NSTextField *field = notification.object;

	if (_rebuilding || saved_names(@[field.stringValue]).count)
		return;
	/* The field is still busy ending, so remove its row after this. */
	dispatch_async(dispatch_get_main_queue(), ^{
		if ([self rowOf:field] != NSNotFound)
			[self remove:((NSStackView *)field.superview)
					     .arrangedSubviews.lastObject];
	});
}

- (NSArray *)control:(NSControl *)control
		   textView:(NSTextView *)text
		completions:(NSArray *)words
	forPartialWordRange:(NSRange)range
	indexOfSelectedItem:(NSInteger *)selected
{
	const NSStringCompareOptions anywhere = NSCaseInsensitiveSearch;
	const NSStringCompareOptions start = anywhere | NSAnchoredSearch;
	NSString *typed = text.string;
	NSMutableArray *first = [NSMutableArray new];
	NSMutableArray *rest = [NSMutableArray new];

	(void)control;
	(void)words;
	(void)range;
	for (NSString *family in NSFontManager.sharedFontManager
		     .availableFontFamilies) {
		NSString *title = title_of(family);

		if ([family rangeOfString:typed options:start].length ||
		    [title rangeOfString:typed options:start].length)
			[first addObject:title];
		else if ([family rangeOfString:typed options:anywhere].length ||
			 [title rangeOfString:typed options:anywhere].length)
			[rest addObject:title];
	}
	/*
	 * Only offer names. A selected one would replace the typed text, so
	 * that typing on would add to the wrong name.
	 */
	*selected = -1;
	return [first arrayByAddingObjectsFromArray:rest];
}

@end
