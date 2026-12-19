#import "Shortcut.h"

/* in the order menus show them */
static const struct {
	unichar code;
	unichar symbol;
	NSEventModifierFlags flag;
} modifiers[] = {
	{ '^', 0x2303, NSEventModifierFlagControl },
	{ '~', 0x2325, NSEventModifierFlagOption },
	{ '$', 0x21e7, NSEventModifierFlagShift },
	{ '@', 0x2318, NSEventModifierFlagCommand },
};

static const size_t n_modifiers = sizeof(modifiers) / sizeof(modifiers[0]);

static NSString *encode(NSEventModifierFlags flags, NSString *key)
{
	NSMutableString *text = [NSMutableString new];
	size_t i;

	for (i = 0; i < n_modifiers; i++)
		if (flags & modifiers[i].flag)
			[text appendFormat:@"%C", modifiers[i].code];
	[text appendString:key];
	return text;
}

/* The key is always the last character, even if it looks like a modifier. */
static NSEventModifierFlags decode(NSString *text, NSString **key)
{
	NSEventModifierFlags flags = 0;
	NSUInteger i;
	size_t m;

	*key = @"";
	if (!text.length)
		return 0;
	*key = [text substringFromIndex:text.length - 1];
	for (i = 0; i < text.length - 1; i++)
		for (m = 0; m < n_modifiers; m++)
			if ([text characterAtIndex:i] == modifiers[m].code)
				flags |= modifiers[m].flag;
	return flags;
}

static NSString *readable(NSString *text)
{
	NSMutableString *title = [NSMutableString new];
	NSString *key;
	NSEventModifierFlags flags = decode(text, &key);
	size_t i;

	if (!key.length)
		return @"None";
	for (i = 0; i < n_modifiers; i++)
		if (flags & modifiers[i].flag)
			[title appendFormat:@"%C", modifiers[i].symbol];
	[title appendString:key.uppercaseString];
	return title;
}

void set_shortcut(NSMenuItem *item, NSString *shortcut)
{
	NSString *key;

	item.keyEquivalentModifierMask = decode(shortcut, &key);
	item.keyEquivalent = key;
}

NSString *shortcut_of(NSMenuItem *item)
{
	NSString *key = item.keyEquivalent;
	NSEventModifierFlags flags = item.keyEquivalentModifierMask;

	if (!key.length)
		return @"";
	/* menus may write shift as an upper case letter */
	if (![key isEqualToString:key.lowercaseString])
		flags |= NSEventModifierFlagShift;
	return encode(flags, key.lowercaseString);
}

static NSMenuItem *item_using(NSMenu *menu, NSString *shortcut)
{
	for (NSMenuItem *item in menu.itemArray) {
		NSMenuItem *inner = item_using(item.submenu, shortcut);

		if (inner)
			return inner;
		if ([shortcut_of(item) isEqualToString:shortcut])
			return item;
	}
	return nil;
}

@implementation ShortcutButton {
	NSString *_key;
	id _monitor;
}

- (instancetype)initWithDefaultsKey:(NSString *)key
{
	NSNotificationCenter *center = NSNotificationCenter.defaultCenter;

	self = [super initWithFrame:NSZeroRect];
	if (!self)
		return nil;
	_key = key;
	self.bezelStyle = NSBezelStyleRounded;
	self.target = self;
	self.action = @selector(startRecording);
	self.toolTip = @"Click, then press the new shortcut. "
			"Delete removes it, Esc cancels.";
	[self.widthAnchor constraintGreaterThanOrEqualToConstant:120].active =
		YES;
	[center addObserver:self
		   selector:@selector(showShortcut)
		       name:NSUserDefaultsDidChangeNotification
		     object:nil];
	[center addObserver:self
		   selector:@selector(stopRecording)
		       name:NSWindowDidResignKeyNotification
		     object:nil];
	[self showShortcut];
	return self;
}

- (NSString *)shortcut
{
	return [NSUserDefaults.standardUserDefaults stringForKey:_key];
}

- (void)showShortcut
{
	if (!_monitor)
		self.title = readable(self.shortcut);
}

- (void)startRecording
{
	__weak ShortcutButton *weak = self;

	if (_monitor)
		return;
	self.title = @"Press Keys";
	/* A monitor sees the keys before the menu can act on them. */
	_monitor = [NSEvent
		addLocalMonitorForEventsMatchingMask:NSEventMaskKeyDown |
						     NSEventMaskLeftMouseDown
					     handler:^NSEvent *(
						     NSEvent *event) {
						     return [weak record:event];
					     }];
}

- (void)stopRecording
{
	if (_monitor)
		[NSEvent removeMonitor:_monitor];
	_monitor = nil;
	[self showShortcut];
}

/* Returns the event if something else should still handle it. */
- (NSEvent *)record:(NSEvent *)event
{
	const unsigned short escape = 53, backspace = 51;
	NSEventModifierFlags flags =
		event.modifierFlags &
		(NSEventModifierFlagControl | NSEventModifierFlagOption |
		 NSEventModifierFlagShift | NSEventModifierFlagCommand);
	NSString *shortcut, *key;
	NSMenuItem *other;

	if (event.type == NSEventTypeLeftMouseDown) {
		[self stopRecording];
		return event;
	}
	if (!flags && event.keyCode == escape) {
		[self stopRecording];
		return nil;
	}
	if (!flags && event.keyCode == backspace) {
		[self save:@""];
		return nil;
	}

	key = [event charactersByApplyingModifiers:0].lowercaseString;
	/*
	 * Without command or control the keys would type text, and keys above
	 * this range, such as arrows, have no readable character.
	 */
	if (!(flags &
	      (NSEventModifierFlagCommand | NSEventModifierFlagControl)) ||
	    key.length != 1 || [key characterAtIndex:0] <= ' ' ||
	    [key characterAtIndex:0] >= NSUpArrowFunctionKey) {
		NSBeep();
		return nil;
	}

	shortcut = encode(flags, key);
	other = item_using(NSApp.mainMenu, shortcut);
	if (other && ![shortcut isEqualToString:self.shortcut]) {
		NSBeep();
		self.title =
			[NSString stringWithFormat:@"Used by %@", other.title];
		return nil;
	}
	[self save:shortcut];
	return nil;
}

- (void)save:(NSString *)shortcut
{
	[NSUserDefaults.standardUserDefaults setObject:shortcut forKey:_key];
	[self stopRecording];
}

@end
