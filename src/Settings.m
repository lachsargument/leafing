#import "Settings.h"

#import "FontList.h"
#import "Shortcut.h"

NSString *const BodyFontsKey = @"BodyFonts";
NSString *const CodeFontsKey = @"CodeFonts";
NSString *const FontSizeKey = @"FontSize";
NSString *const MaxWidthKey = @"MaxWidth";
NSString *const WindowListShortcutKey = @"WindowListShortcut";
NSString *const FileTreeShortcutKey = @"FileTreeShortcut";

static const double min_font_size = 9;
static const double max_font_size = 48;
static const CGFloat control_width = 320;

@implementation SettingsController

+ (void)registerDefaults
{
	NSDictionary *initial = @{
		BodyFontsKey: @[],
		CodeFontsKey: @[],
		FontSizeKey: @16,
		MaxWidthKey: @980,
		WindowListShortcutKey: @"~@l",
		FileTreeShortcutKey: @"~@t",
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

static NSView *font_list(NSString *key)
{
	return [[FontList alloc] initWithDefaultsKey:key width:control_width];
}

static NSTextField *number_field(NSString *key, double min, double max)
{
	NSNumberFormatter *format = [NSNumberFormatter new];
	NSTextField *field = [NSTextField new];

	format.minimum = @(min);
	format.maximum = @(max);
	/* the slider produces fractions */
	format.maximumFractionDigits = 0;
	field.formatter = format;
	[field.widthAnchor constraintEqualToConstant:48].active = YES;
	bind_setting(field, NSValueBinding, key);
	return field;
}

static NSView *size_field(void)
{
	NSStepper *stepper = [NSStepper new];

	stepper.minValue = min_font_size;
	stepper.maxValue = max_font_size;
	bind_setting(stepper, NSValueBinding, FontSizeKey);
	return [NSStackView stackViewWithViews:@[
		number_field(FontSizeKey, min_font_size, max_font_size), stepper
	]];
}

static NSView *width_field(void)
{
	NSSlider *slider = [NSSlider sliderWithValue:0
					    minValue:480
					    maxValue:1600
					      target:nil
					      action:NULL];
	/* The field goes further than the slider, for very wide screens. */
	NSStackView *stack = [NSStackView stackViewWithViews:@[
		slider, number_field(MaxWidthKey, slider.minValue, 9999)
	]];

	bind_setting(slider, NSValueBinding, MaxWidthKey);
	[stack.widthAnchor constraintEqualToConstant:control_width].active =
		YES;
	return stack;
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
	NSBox *line = [NSBox new];
	NSGridView *grid = [NSGridView gridViewWithViews:@[
		@[label(@"Text font:"), font_list(BodyFontsKey)],
		@[label(@"Code font:"), font_list(CodeFontsKey)],
		@[label(@"Text size:"), size_field()],
		@[label(@"Maximum width:"), width_field()],
		@[
			label(@"Window List shortcut:"),
			[[ShortcutField alloc]
				initWithDefaultsKey:WindowListShortcutKey]
		],
		@[
			label(@"File Tree shortcut:"),
			[[ShortcutField alloc]
				initWithDefaultsKey:FileTreeShortcutKey]
		],
		@[line],
		@[reset],
	]];
	NSView *content = window.contentView;
	NSGridRow *lineRow, *resetRow;
	NSLayoutConstraint *shrink;

	self = [super initWithWindow:window];
	if (!self)
		return nil;

	/* set the button apart, as it changes all of the settings above */
	line.boxType = NSBoxSeparator;
	lineRow = [grid cellForView:line].row;
	[lineRow mergeCellsInRange:NSMakeRange(0, 2)];
	lineRow.topPadding = 10;
	lineRow.bottomPadding = 6;
	/* bottom left, as in TextEdit; merged so it cannot widen the labels */
	resetRow = [grid cellForView:reset].row;
	[resetRow mergeCellsInRange:NSMakeRange(0, 2)];
	[grid cellForView:reset].xPlacement = NSGridCellPlacementLeading;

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
	/*
	 * A window grows with its content by itself but keeps its size when
	 * the content shrinks, unless something pulls harder than that.
	 */
	shrink = [content.heightAnchor constraintEqualToConstant:0];
	shrink.priority = NSLayoutPriorityWindowSizeStayPut + 1;
	shrink.active = YES;
	window.title = @"Settings";
	[window center];
	return self;
}

@end
