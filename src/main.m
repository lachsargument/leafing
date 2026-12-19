#import "AppDelegate.h"

int main(void)
{
	@autoreleasepool {
		/* NSApplication does not retain its delegate. */
		static AppDelegate *delegate;

		delegate = [AppDelegate new];
		NSApplication.sharedApplication.delegate = delegate;
		[NSApp run];
	}
	return 0;
}
