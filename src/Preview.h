#import <Cocoa/Cocoa.h>
#import <Quartz/Quartz.h>

/* Quick Look preview of a Markdown file. Runs in the extension in PlugIns. */
@interface PreviewController : NSViewController <QLPreviewingController>
@end
