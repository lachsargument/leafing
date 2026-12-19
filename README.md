# Leafing

A read-only viewer for GitHub Flavored Markdown on macOS. It does not edit.

- Looks like GitHub, in light and dark mode
- Tables, task lists, footnotes, alerts, raw HTML and highlighted code
- Your choice of text font, code font, text size and column width
- Updates when another program changes the file, and keeps your place

Scripts inside documents never run.

## Build

You need macOS 12 or later and the Xcode Command Line Tools. You do not need
Xcode, an Apple developer account or a network connection.

```sh
xcode-select --install   # once, if you do not have the tools
make
make install             # copies Leafing.app to /Applications
```

Use `make install INSTALL_DIR=~/Applications` to install somewhere else.

To open Markdown files with Leafing by default, select one in Finder, choose
File > Get Info, pick Leafing under "Open with", and click "Change All…".

## Downloaded releases

Release builds are not notarized by Apple, so macOS blocks them the first time.
Either build from source, which avoids this, or allow the app once:

1. Open Leafing and dismiss the warning.
2. Go to System Settings > Privacy & Security and click "Open Anyway".

This command does the same:

```sh
xattr -dr com.apple.quarantine /Applications/Leafing.app
```

## Not supported

Math, Mermaid diagrams, emoji shortcodes such as `:tada:`, and search within a
document.

## License

[BSD 2-Clause](LICENSE). Bundled third-party code keeps its own licenses, listed
in [THIRD_PARTY_LICENSES.md](THIRD_PARTY_LICENSES.md).
