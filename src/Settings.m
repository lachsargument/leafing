#import "Settings.h"

NSString *const BodyFontKey = @"BodyFont";
NSString *const CodeFontKey = @"CodeFont";
NSString *const FontSizeKey = @"FontSize";
NSString *const MaxWidthKey = @"MaxWidth";

static const double min_font_size = 9;
static const double max_font_size = 48;

@implementation SettingsController

+ (void)registerDefaults
{
	NSDictionary *initial = @{
		BodyFontKey: @"default",
		CodeFontKey: @"default",
		FontSizeKey: @16,
		MaxWidthKey: @980,
	};

	[NSUserDefaults.standardUserDefaults registerDefaults:initial];
	/* "Restore Defaults" resets to these. */
	NSUserDefaultsController.sharedUserDefaultsController.initialValues =
		initial;
}

+ (void)changeFontSizeBy:(double)points
{
	NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
	double size = [defaults doubleForKey:FontSizeKey] + points;

	[defaults setDouble:MIN(MAX(size, min_font_size), max_font_size)
		     forKey:FontSizeKey];
}

static void bind_setting(NSView *view, NSString *binding, NSString *key)
{
	[view bind:binding
		   toObject:NSUserDefaultsController.sharedUserDefaultsController
		withKeyPath:[@"values." stringByAppendingString:key]
		    options:nil];
}

static NSPopUpButton *font_popup(NSString *key)
{
	NSPopUpButton *popup = [NSPopUpButton new];
	NSFontManager *fonts = NSFontManager.sharedFontManager;

	[popup addItemWithTitle:@"GitHub Default"];
	popup.lastItem.representedObject = @"default";
	[popup.menu addItem:NSMenuItem.separatorItem];
	/*
	 * List every family for code too. Many CJK monospaced fonts do not set
	 * the fixed-pitch flag, so filtering on it would hide them.
	 */
	for (NSString *family in fonts.availableFontFamilies) {
		NSString *title = [fonts localizedNameForFamily:family
							   face:nil];
		NSMenuItem *item = [[NSMenuItem alloc] initWithTitle:title
							      action:NULL
						       keyEquivalent:@""];

		item.representedObject = family;
		[popup.menu addItem:item];
	}
	[popup.widthAnchor constraintEqualToConstant:260].active = YES;
	bind_setting(popup, NSSelectedObjectBinding, key);
	return popup;
}

static NSView *size_field(void)
{
	NSNumberFormatter *format = [NSNumberFormatter new];
	NSTextField *field = [NSTextField new];
	NSStepper *stepper = [NSStepper new];

	format.minimum = @(min_font_size);
	format.maximum = @(max_font_size);
	field.formatter = format;
	[field.widthAnchor constraintEqualToConstant:48].active = YES;
	stepper.minValue = min_font_size;
	stepper.maxValue = max_font_size;
	bind_setting(field, NSValueBinding, FontSizeKey);
	bind_setting(stepper, NSValueBinding, FontSizeKey);
	return [NSStackView stackViewWithViews:@[field, stepper]];
}

static NSView *width_slider(void)
{
	NSSlider *slider = [NSSlider sliderWithValue:0
					    minValue:480
					    maxValue:1600
					      target:nil
					      action:NULL];

	bind_setting(slider, NSValueBinding, MaxWidthKey);
	return slider;
}

- (instancetype)init
{
	NSWindowStyleMask style = NSWindowStyleMaskTitled |
				  NSWindowStyleMaskClosable;
	NSWindow *window = [[NSWindow alloc]
		initWithContentRect:NSZeroRect
			  styleMask:style
			    backing:NSBackingStoreBuffered
			      defer:YES];
	NSTextField * (^label)(NSString *) = ^(NSString *text) {
		return [NSTextField labelWithString:text];
	};
	NSButton *reset = [NSButton
		buttonWithTitle:@"Restore Defaults"
			 target:NSUserDefaultsController
					.sharedUserDefaultsController
			 action:@selector(revertToInitialValues:)];
	NSGridView *grid = [NSGridView gridViewWithViews:@[
		@[label(@"Text font:"), font_popup(BodyFontKey)],
		@[label(@"Code font:"), font_popup(CodeFontKey)],
		@[label(@"Text size:"), size_field()],
		@[label(@"Maximum width:"), width_slider()],
		@[NSGridCell.emptyContentView, reset],
	]];
	NSView *content = window.contentView;

	self = [super initWithWindow:window];
	if (!self)
		return nil;

	grid.rowAlignment = NSGridRowAlignmentFirstBaseline;
	[grid columnAtIndex:0].xPlacement = NSGridCellPlacementTrailing;
	grid.translatesAutoresizingMaskIntoConstraints = NO;
	[content addSubview:grid];
	[NSLayoutConstraint activateConstraints:@[
		[grid.topAnchor constraintEqualToAnchor:content.topAnchor
					       constant:20],
		[grid.bottomAnchor constraintEqualToAnchor:content.bottomAnchor
						  constant:-20],
		[grid.leadingAnchor
			constraintEqualToAnchor:content.leadingAnchor
				       constant:20],
		[grid.trailingAnchor
			constraintEqualToAnchor:content.trailingAnchor
				       constant:-20],
	]];
	window.title = @"Settings";
	[window center];
	return self;
}

@end
