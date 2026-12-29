# Needs only the Xcode Command Line Tools (xcode-select --install).

BUILD ?= build
ARCHS ?= $(shell uname -m)
CFLAGS ?= -O2 -g
# "-" signs ad hoc, which needs no Apple developer account.
SIGN_IDENTITY ?= -
INSTALL_DIR ?= /Applications

VERSION := $(shell plutil -extract CFBundleShortVersionString raw \
	resources/Info.plist)
BUILD_NUMBER := $(shell plutil -extract CFBundleVersion raw \
	resources/Info.plist)
APP := $(BUILD)/Leafing.app
PREVIEW := Contents/PlugIns/Preview.appex/Contents
DMG := $(BUILD)/Leafing-$(VERSION).dmg
DMG_ROOT := $(BUILD)/dmg
TEST_APP := $(BUILD)/test/app-test
CMARK := vendor/cmark-gfm

# must match LSMinimumSystemVersion in resources/Info.plist
TARGET := $(addprefix -arch ,$(ARCHS)) -mmacosx-version-min=12.0
INCLUDES := -Isrc -I$(CMARK)/src/include -I$(CMARK)/extensions/include
WARNINGS := -Wall -Wextra -pedantic
# -MP keeps the build working after a header is deleted.
DEPFLAGS := -MMD -MP
FRAMEWORKS := -framework Cocoa -framework UniformTypeIdentifiers -framework WebKit

APP_SRC := $(wildcard src/*.c src/*.m)
CMARK_SRC := $(wildcard $(CMARK)/src/*.c $(CMARK)/extensions/*.c)
APP_OBJ := $(APP_SRC:%=$(BUILD)/obj/%.o)
CMARK_OBJ := $(CMARK_SRC:%=$(BUILD)/obj/%.o)
TEST_OBJ := $(BUILD)/obj/tests/test_markdown.c.o $(BUILD)/obj/tests/test_app.m.o
PAGE := $(addprefix resources/,viewer.html viewer.js viewer.css \
	github-markdown.css mathjax.js) vendor/highlight.js/highlight.min.js
RESOURCES := $(filter-out resources/Info.plist,$(wildcard resources/*)) \
	vendor/highlight.js/highlight.min.js THIRD_PARTY_LICENSES.md

.PHONY: all test install dist format clean
all: $(APP)

$(BUILD)/obj/vendor/%.c.o: vendor/%.c Makefile
	@mkdir -p $(@D)
	$(CC) -c -std=c11 -w $(CFLAGS) $(TARGET) $(INCLUDES) -o $@ $<

$(BUILD)/obj/%.c.o: %.c Makefile
	@mkdir -p $(@D)
	$(CC) -c -std=c11 $(WARNINGS) $(CFLAGS) $(TARGET) $(INCLUDES) $(DEPFLAGS) -o $@ $<

$(BUILD)/obj/%.m.o: %.m Makefile
	@mkdir -p $(@D)
	$(CC) -c -std=c11 -fobjc-arc $(WARNINGS) $(CFLAGS) $(TARGET) $(INCLUDES) \
		$(DEPFLAGS) -o $@ $<

# The Quick Look extension has the same code as the app, but another entry point.
# It loads the page from its own bundle, so it gets a copy of those files.
# It calls nothing in Quartz, but does not start unless that is loaded.
$(APP): $(APP_OBJ) $(CMARK_OBJ) $(RESOURCES) resources/Info.plist \
		$(wildcard preview/*)
	rm -rf $@
	mkdir -p $@/Contents/MacOS $@/Contents/Resources
	cp resources/Info.plist $@/Contents/
	cp $(RESOURCES) $@/Contents/Resources/
	$(CC) $(TARGET) $(FRAMEWORKS) -o $@/Contents/MacOS/Leafing \
		$(APP_OBJ) $(CMARK_OBJ)
	mkdir -p $@/$(PREVIEW)/MacOS $@/$(PREVIEW)/Resources
	cp preview/Info.plist $@/$(PREVIEW)/
	plutil -replace CFBundleShortVersionString -string $(VERSION) \
		$@/$(PREVIEW)/Info.plist
	plutil -replace CFBundleVersion -string $(BUILD_NUMBER) \
		$@/$(PREVIEW)/Info.plist
	cp $(PAGE) $@/$(PREVIEW)/Resources/
	$(CC) $(TARGET) $(FRAMEWORKS) -framework Quartz -fapplication-extension \
		-e _NSExtensionMain -o $@/$(PREVIEW)/MacOS/Preview \
		$(APP_OBJ) $(CMARK_OBJ)
	codesign --force --sign "$(SIGN_IDENTITY)" \
		--entitlements preview/Preview.entitlements $@/$(dir $(PREVIEW))
	codesign --force --sign "$(SIGN_IDENTITY)" $@

# The app test drives the real classes, so it runs from a copy of the bundle.
# The copy must not end in .app: macOS would then offer it as a second "Leafing"
# for opening Markdown files, and choosing it runs the tests instead. Its own
# identifier keeps it away from the user's settings.
$(TEST_APP): $(APP) $(TEST_OBJ)
	rm -rf $@
	mkdir -p $(@D)
	cp -R $(APP) $@
	plutil -replace CFBundleIdentifier \
		-string io.github.lachsargument.Leafing.test $@/Contents/Info.plist
	$(CC) $(TARGET) $(FRAMEWORKS) -o $@/Contents/MacOS/Leafing \
		$(BUILD)/obj/tests/test_app.m.o \
		$(filter-out %/main.m.o,$(APP_OBJ)) $(CMARK_OBJ)
	codesign --force --sign - $@

$(BUILD)/test/test_markdown: $(BUILD)/obj/tests/test_markdown.c.o \
		$(BUILD)/obj/src/markdown.c.o $(CMARK_OBJ)
	@mkdir -p $(@D)
	$(CC) $(TARGET) -o $@ $^

test: $(BUILD)/test/test_markdown $(TEST_APP)
	$(BUILD)/test/test_markdown
	$(TEST_APP)/Contents/MacOS/Leafing

install: $(APP)
	rm -rf "$(INSTALL_DIR)/Leafing.app"
	cp -R $(APP) "$(INSTALL_DIR)/"

# The app moves into the disk image folder, which is then deleted, so that no
# second Leafing.app stays behind for Finder to offer.
dist:
	$(MAKE) BUILD=$(BUILD)/universal ARCHS="arm64 x86_64"
	rm -rf $(DMG_ROOT)
	mkdir -p $(DMG_ROOT)
	mv $(BUILD)/universal/Leafing.app $(DMG_ROOT)/
	ln -s /Applications $(DMG_ROOT)/Applications
	hdiutil create -volname Leafing -srcfolder $(DMG_ROOT) -ov -format UDZO \
		$(DMG)
	rm -rf $(DMG_ROOT)

format:
	xcrun clang-format -i src/*.[chm] tests/*.[cm] icon/*.m

clean:
	rm -rf $(BUILD)

-include $(APP_OBJ:.o=.d) $(TEST_OBJ:.o=.d)
