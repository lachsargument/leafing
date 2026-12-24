#import <Cocoa/Cocoa.h>

/*
 * Shortcuts are stored as text in the notation macOS itself uses for custom
 * menu shortcuts: ^ control, ~ option, $ shift and @ command, then the key.
 * Command-L is "@l". An empty string means no shortcut.
 */

void set_shortcut(NSMenuItem *item, NSString *shortcut);
NSString *shortcut_of(NSMenuItem *item);

/*
 * Records a shortcut into a user default: click it, then press the keys. It
 * looks like a search field, whose clear button removes the shortcut.
 */
@interface ShortcutField : NSSearchField

- (instancetype)initWithDefaultsKey:(NSString *)key;

@end
