<p align="center">
  <img src="icon/readme.png" width="128" height="128" alt="Leafing app icon">
</p>

<h1 align="center">Leafing</h1>

<p align="center">A native, read-only GitHub Flavored Markdown viewer for macOS.</p>
<p align="center">Built with AppKit, WKWebView, and cmark-gfm.</p>

## Features

- Renders GitHub Flavored Markdown.
- Uses GitHub's stylesheet.
- Highlights fenced code blocks.
- Reloads modified files automatically.
- Previews Markdown files in Finder when you press the space bar.
- Includes Find bar (`⌘F`), floating Window List (`⌘L`), and File Tree (`⌘T`)

### Not supported yet

- Math
- Mermaid diagrams
- Emoji shortcodes such as `:tada:`

### Security

- Page JavaScript is disabled.
- Blocks frames, plugins, forms and remote stylesheets in raw HTML.
- Remote images and media still load.
- Reveals non-Markdown local file links in Finder (instead of opening them).

## Install

You need:

- macOS 12 or later

Download the universal binary from [GitHub Release](https://github.com/lachsargument/leafing/releases/latest).

Open the `.dmg` file and drag *Leafing.app* to *Applications*.

Release builds are not notarized by Apple, so macOS blocks them the first time.
Either [build from source](#build), which avoids this, or allow the app once:

1. Open *Leafing.app* and dismiss the warning.
2. Go to *System Settings* > *Privacy & Security* and click *"Open Anyway"*.

Or run this command in Terminal:

```sh
xattr -dr com.apple.quarantine /Applications/Leafing.app
```

## Usage

### Open by default

To open Markdown files with Leafing by default:

1. Right-click a Markdown file in Finder.
2. Choose *Get Info*.
3. Pick *Leafing.app* under *"Open with"*.
4. Click *"Change All…"*.

### File access

Leafing does not ask for access to all your files. When a document needs another file, such as an image, macOS may ask whether Leafing can access that file's location.

You can allow or decline. If you decline, the document will be opened without that
file.

To change your answer later:

1. Go to *System Settings* > *Privacy & Security* > *Files & Folders*.
2. Turn the locations under *Leafing* on or off.

If you do not want to allow each location separately:

1. Go to *System Settings* > *Privacy & Security* > *Full Disk Access*.
2. Add *Leafing.app*.

### Preview in Finder

Open *Leafing.app* once. Then select a Markdown file in Finder and press the space
bar. You will see the preview. Web links do not open in the preview.

If another app still shows the preview:

1. Go to *System Settings* > *General* > *Login Items & Extensions* > *Quick Look*.
2. Turn that app off.

## Build

You need:

- macOS 12 or later
- Command Line Tools for Xcode

You don't need the Xcode app or an internet connection.

```sh
xcode-select --install   # if you do not have the Command Line Tools
make
make install             # copy Leafing.app to /Applications
```

Use `make install INSTALL_DIR=~/Applications` to install somewhere else.

## License

Leafing is licensed under [BSD 2-Clause](LICENSE).

Licenses of bundled third-party code are listed
in [third-party licenses](THIRD_PARTY_LICENSES.md).
