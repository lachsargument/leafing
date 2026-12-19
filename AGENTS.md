# Leafing

Read-only GitHub Flavored Markdown viewer for macOS. Objective-C, AppKit and
WKWebView, with the parser in C.

## Commands

- `make`: build `build/Leafing.app`
- `make test`: parser test, then an end-to-end test in a real web view
- `make format`: run clang-format on `src` and `tests`
- `make install`: copy the app to `/Applications` (`INSTALL_DIR` to change)
- `make dist`: universal release disk image, `build/Leafing-<version>.dmg`. The
  version comes from `resources/Info.plist`.
- `./scripts/update-markdown-css.sh`: refresh `resources/github-markdown.css`
  from github.com. Maintainers only; needs Node 18+ and network access. Review
  the diff before committing.

## Releasing

1. In `resources/Info.plist`, set `CFBundleShortVersionString` and add one to
   `CFBundleVersion`. Commit and push.
2. Publish a GitHub release with the tag `v<version>`. The workflow in
   `.github/workflows/release.yml` then builds the disk image and attaches it.

## Constraints

- Users build the app themselves, so it must build offline with only the
  Command Line Tools. That rules out nibs, asset catalogs and Xcode projects.
- No Mac App Store and no notarization. The app is not sandboxed.
- Documents are untrusted. Page scripts stay off; `viewer.js` runs in an
  isolated content world.

## Notes

- Never edit `resources/github-markdown.css` by hand. Overrides go in
  `resources/viewer.css` so that a refresh cannot drop them.
- Do not use dashes as separators in UI text.
- `vendor/` holds unmodified upstream files: swift-cmark 0.9.0 (`src` and
  `extensions` without the build files) and the common build of highlight.js
  11.13.0 from `@highlightjs/cdn-assets`.
