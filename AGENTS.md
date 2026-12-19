# Leafing

Read-only GitHub Flavored Markdown viewer for macOS (AppKit + WKWebView).

## Commands

- `./scripts/update-markdown-css.sh`: refresh `resources/github-markdown.css`
  from github.com. Maintainers only; needs Node 18+ and network access. Review
  the diff before committing.

## Notes

- Never edit `resources/github-markdown.css` by hand. Put font and layout
  overrides in a separate stylesheet so that a refresh cannot drop them.
