/*
 * Strip legacy icon bitmaps from Assets.car while keeping macOS 26+ layers.
 * Older macOS prefers those bitmaps over Leafing.icns, and actool has no flag
 * to omit them. Uses private CoreUI at maintainer build time only.
 */
#import <Foundation/Foundation.h>

#include <dlfcn.h>
#include <err.h>

/* CoreUI key attribute and icon part IDs. */
enum { ATTR_END = 0, ATTR_PART = 2 };
enum { PART_ICON_INDEX = 218, PART_ICON_BITMAP = 220, PART_ICON_LAYERS = 245 };

struct key_token {
	uint16_t attr;
	uint16_t value;
};

struct key_format {
	uint32_t tag;
	uint32_t version;
	uint32_t count;
	uint32_t attrs[];
};

typedef void (^EntryBlock)(const struct key_token *key, NSData *data);

@interface CUIMutableCommonAssetStorage : NSObject
- (instancetype)initWithPath:(NSString *)path forWriting:(BOOL)writing;
- (NSData *)keyFormatData;
- (void)enumerateKeysAndObjectsWithoutIgnoringUsingBlock:(EntryBlock)block;
- (void)removeAssetForKey:(const void *)key withLength:(size_t)len;
- (uint16_t)renditionCount;
- (void)setRenditionCount:(uint16_t)count;
- (BOOL)writeToDiskAndCompact:(BOOL)compact;
@end

int main(int argc, char **argv)
{
	if (argc != 2)
		errx(1, "usage: strip-bitmaps Assets.car");
	if (!dlopen("/System/Library/PrivateFrameworks/CoreUI.framework/CoreUI",
		    RTLD_NOW))
		errx(1, "%s", dlerror());

	CUIMutableCommonAssetStorage *car =
		[[NSClassFromString(@"CUIMutableCommonAssetStorage") alloc]
			initWithPath:@(argv[1])
			  forWriting:YES];
	if (!car)
		errx(1, "cannot open %s", argv[1]);

	NSData *formatData = car.keyFormatData;
	const struct key_format *format = formatData.bytes;
	NSMutableArray<NSData *> *bitmaps = [NSMutableArray array];
	__block int layers = 0;
	[car enumerateKeysAndObjectsWithoutIgnoringUsingBlock:^(
		     const struct key_token *key, NSData *data) {
		/* On-disk keys store values ordered by keyFormatData. */
		uint16_t values[format->count];
		int part = 0;

		memset(values, 0, sizeof(values));
		for (; key->attr != ATTR_END; key++) {
			if (key->attr == ATTR_PART)
				part = key->value;
			for (uint32_t i = 0; i < format->count; i++)
				if (format->attrs[i] == key->attr)
					values[i] = key->value;
		}
		if (part == PART_ICON_LAYERS)
			layers++;
		if (part == PART_ICON_INDEX || part == PART_ICON_BITMAP)
			[bitmaps
				addObject:[NSData dataWithBytes:values
							 length:sizeof(values)]];
	}];

	/* Abort if actool changes CoreUI numbering. */
	if (!layers || !bitmaps.count)
		errx(1, "unexpected contents: %d layered icons, %lu bitmaps",
		     layers, (unsigned long)bitmaps.count);

	for (NSData *key in bitmaps)
		[car removeAssetForKey:key.bytes withLength:key.length];
	/* CoreUI does not decrement renditionCount on removal. */
	[car setRenditionCount:car.renditionCount - bitmaps.count];
	if (![car writeToDiskAndCompact:YES])
		errx(1, "cannot write %s", argv[1]);
	return 0;
}
