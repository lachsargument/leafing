For Linux and BSD, see [Leafing Go](cmd/leafing/README.md), the command line
version.

---

<p align="center">
  <img src="icon/readme.png" width="128" height="128" alt="Leafing app icon">
</p>

<h1 align="center">Leafing</h1>

<p align="center">
  A native, read-only GitHub Flavored Markdown viewer for macOS.<br>
  Built with AppKit, WKWebView, and cmark-gfm.
</p>

<p align="center">
  <picture>
    <source
      media="(prefers-color-scheme: dark)"
      srcset="https://github.com/user-attachments/assets/f2fc4d59-c1dc-4978-af05-0c3ddd006edf">
    <img
      src="https://github.com/user-attachments/assets/28ae642c-f6d9-49c3-86c6-87f155d79c64"
      width="900"
      alt="Leafing windows showing math, an alert, a table, highlighted code, and the Window List">
  </picture>
</p>

## Description

Leafing displays Markdown files using GitHub's stylesheet. It highlights
fenced code blocks, renders LaTeX math, and reloads a file when the file
changes. Its Quick Look extension previews Markdown files in Finder. It
exports documents to PDF or HTML.

Find (`⌘F`) searches the document. The Window List (`⌥⌘L`) lists the open
documents.

Mermaid diagrams and emoji shortcodes such as `:tada:` are not supported.

## Install

Leafing requires macOS 12 or later.

### Homebrew

```sh
brew install --cask lachsargument/tap/leafing
```

To upgrade:

```sh
brew upgrade --cask leafing
```

### Manual

Download the universal build from
[GitHub Releases](https://github.com/lachsargument/leafing/releases/latest).
Open the `.dmg` file and drag Leafing.app to Applications.

### Gatekeeper

The prebuilt application is not notarized by Apple, and macOS may refuse to
open it. [Build from source](#build) to avoid the refusal, or allow the
application once:

1. Open Leafing.app and dismiss the warning.
2. In System Settings > Privacy & Security, click "Open Anyway".

## Usage

### Open by default

To open Markdown files with Leafing by default:

1. In Finder, right-click a Markdown file and choose Get Info.
2. Under "Open with", choose Leafing.app.
3. Click "Change All…".

### Preview in Finder

Open Leafing.app once. Then select a Markdown file in Finder and press the
space bar. Web links do not open in the preview.

If another application provides the preview, disable that application's
extension in System Settings > General > Login Items & Extensions > Quick Look.

## Security

- JavaScript in documents does not run.
- Remote images and media are still loaded.
- Links to non-Markdown files reveal the file in Finder instead of opening it.

## Build

Building requires macOS 12 or later and the Command Line Tools for Xcode. To
install the Command Line Tools:

```sh
xcode-select --install
```

To build and install Leafing:

```sh
git clone https://github.com/lachsargument/leafing.git
cd leafing
make
make install  # copy Leafing.app to /Applications
```

## Uninstall

### Homebrew

```sh
brew uninstall --cask --zap leafing
```

### Manual

Move Leafing.app to the Trash, and remove its settings:

```sh
defaults delete io.github.lachsargument.Leafing
```

## License

Leafing is licensed under the [BSD 2-Clause License](LICENSE).
Licenses of bundled third-party code are listed in
[third-party licenses](THIRD_PARTY_LICENSES.md).
