#import "FontList.h"

@interface FontList () <NSTokenFieldDelegate>
@end

@implementation FontList {
	NSString *_key;
	NSTokenField *_field;
	NSPopUpButton *_menu;
	NSLayoutConstraint *_height;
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

/* Keeps installed families and the first of any duplicates. */
static NSArray *installed(NSArray *names)
{
	NSMutableOrderedSet *families = [NSMutableOrderedSet new];

	for (NSString *name in names) {
		NSString *family = family_named(name);

		if (family)
			[families addObject:family];
	}
	return families.array;
}

- (instancetype)initWithDefaultsKey:(NSString *)key width:(CGFloat)width
{
	self = [super initWithFrame:NSZeroRect];
	if (!self)
		return nil;

	_key = key;
	_field = [NSTokenField new];
	_field.delegate = self;
	_field.placeholderString = @"GitHub Default";
	_field.toolTip = @"Fonts in order of preference. Each one fills in for "
			  "characters that the fonts before it lack.";
	_menu = [self fontMenu];
	[self addArrangedSubview:_field];
	[self addArrangedSubview:_menu];
	self.alignment = NSLayoutAttributeTop;
	[self.widthAnchor constraintEqualToConstant:width].active = YES;
	_height = [_field.heightAnchor constraintEqualToConstant:0];
	_height.active = YES;

	[NSNotificationCenter.defaultCenter
		addObserver:self
		   selector:@selector(showFonts)
		       name:NSUserDefaultsDidChangeNotification
		     object:nil];
	[self showFonts];
	return self;
}

/*
 * The menu lists every family for code too. Many CJK monospaced fonts do not
 * set the fixed-pitch flag, so filtering on it would hide them.
 */
- (NSPopUpButton *)fontMenu
{
	NSPopUpButton *menu = [[NSPopUpButton alloc] initWithFrame:NSZeroRect
							 pullsDown:YES];

	/* The first item of a pull-down menu is the label of its button. */
	[menu addItemWithTitle:@"Add"];
	for (NSString *family in NSFontManager.sharedFontManager
		     .availableFontFamilies) {
		NSMenuItem *item = [[NSMenuItem alloc]
			initWithTitle:title_of(family)
			       action:@selector(addFont:)
			keyEquivalent:@""];

		item.target = self;
		item.representedObject = family;
		[menu.menu addItem:item];
	}
	[menu setContentHuggingPriority:NSLayoutPriorityRequired
			 forOrientation:NSLayoutConstraintOrientationHorizontal];
	return menu;
}

- (NSArray *)fonts
{
	return [NSUserDefaults.standardUserDefaults arrayForKey:_key];
}

- (void)save:(NSArray *)fonts
{
	if (![fonts isEqual:self.fonts])
		[NSUserDefaults.standardUserDefaults setObject:fonts
							forKey:_key];
}

- (void)showFonts
{
	/*
	 * Typing saves as it goes, so the two differ only if the setting was
	 * changed elsewhere. Otherwise keep a name that is half typed.
	 */
	if (![installed(_field.objectValue) isEqual:self.fonts])
		_field.objectValue = self.fonts;
	[self fitHeight];
}

- (void)layout
{
	[super layout];
	[self fitHeight];
}

/* Grow with the tokens, as any that do not fit would be invisible. */
- (void)fitHeight
{
	NSRect bounds = _field.bounds;

	bounds.size.height = CGFLOAT_MAX;
	_height.constant =
		MAX([_field.cell cellSizeForBounds:bounds].height, 22);
}

- (void)addFont:(NSMenuItem *)item
{
	/* finish any typing first, so that it is not lost */
	[self.window makeFirstResponder:nil];
	[self save:installed([self.fonts
			   arrayByAddingObject:item.representedObject])];
}

- (void)controlTextDidChange:(NSNotification *)notification
{
	(void)notification;
	[self save:installed(_field.objectValue)];
	[self fitHeight];
}

- (void)controlTextDidEndEditing:(NSNotification *)notification
{
	(void)notification;
	[self save:installed(_field.objectValue)];
	/* The field takes a new value only after this returns. */
	dispatch_async(dispatch_get_main_queue(), ^{
		self->_field.objectValue = self.fonts;
		[self fitHeight];
	});
}

- (NSArray *)tokenField:(NSTokenField *)field
	completionsForSubstring:(NSString *)text
		   indexOfToken:(NSInteger)token
	    indexOfSelectedItem:(NSInteger *)selected
{
	const NSStringCompareOptions anywhere = NSCaseInsensitiveSearch;
	const NSStringCompareOptions start = anywhere | NSAnchoredSearch;
	NSMutableArray *first = [NSMutableArray new];
	NSMutableArray *rest = [NSMutableArray new];

	(void)field;
	(void)token;
	for (NSString *family in NSFontManager.sharedFontManager
		     .availableFontFamilies) {
		NSString *title = title_of(family);

		if ([family rangeOfString:text options:start].length ||
		    [title rangeOfString:text options:start].length)
			[first addObject:title];
		else if ([family rangeOfString:text options:anywhere].length ||
			 [title rangeOfString:text options:anywhere].length)
			[rest addObject:title];
	}
	/*
	 * Only offer names. A selected one would replace the typed text, so
	 * that typing on would add to the wrong name.
	 */
	*selected = -1;
	return [first arrayByAddingObjectsFromArray:rest];
}

- (NSArray *)tokenField:(NSTokenField *)field
	shouldAddObjects:(NSArray *)tokens
		 atIndex:(NSUInteger)index
{
	NSArray *families = installed(tokens);

	(void)field;
	(void)index;
	/* a misspelled name would otherwise be skipped without a word */
	if (families.count < tokens.count)
		NSBeep();
	return families;
}

- (NSString *)tokenField:(NSTokenField *)field
	displayStringForRepresentedObject:(NSString *)family
{
	(void)field;
	return title_of(family);
}

- (NSString *)tokenField:(NSTokenField *)field
	editingStringForRepresentedObject:(NSString *)family
{
	(void)field;
	return title_of(family);
}

@end
