# Leafing

A read-only viewer for GitHub Flavored Markdown on macOS. It does not edit.

## Build

You need:

- macOS 12 or later
- Command Line Tools for Xcode

You don't need the Xcode app or Internet connection.

```sh
xcode-select --install   # if you do not have the Command Line Tools
make
make install             # copy Leafing.app to /Applications
```

Use `make install INSTALL_DIR=~/Applications` to install somewhere else.

To open Markdown files with Leafing by default:
1. Right click a markdown file in Finder
2. Choose *Get Info*
3. Pick *Leafing.app* under *"Open with"*
4. Click *"Change All…"*

## Downloaded releases

Open the `.dmg` file and drag *Leafing.app* to *Applications*.

Release builds are not notarized by Apple, so macOS blocks them the first time.
Either build from source, which avoids this, or allow the app once:

1. Open *Leafing.app* and dismiss the warning.
2. Go to *System Settings* > *Privacy & Security* and click *"Open Anyway"*.

This command does the same:

```sh
xattr -dr com.apple.quarantine /Applications/Leafing.app
```

## Not supported

- Math
- Mermaid diagrams
- emoji shortcodes such as `:tada:`

## License

Leafing is licensed under [BSD 2-Clause](LICENSE).

Licenses of bundled third-party code are listed
in [third-party licenses](THIRD_PARTY_LICENSES.txt).
