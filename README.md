<p align="center">
  <img src="icon/readme.png" width="128" height="128" alt="Leafing app icon">
</p>

<h1 align="center">Leafing</h1>

<p align="center">A native, read-only GitHub Flavored Markdown viewer for macOS.</p>

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="https://github.com/user-attachments/assets/f2fc4d59-c1dc-4978-af05-0c3ddd006edf">
    <img src="https://github.com/user-attachments/assets/28ae642c-f6d9-49c3-86c6-87f155d79c64" width="900" alt="Leafing windows showing math, an alert, a table, highlighted code and the Window List">
  </picture>
</p>

## Features

- GitHub Flavored Markdown with GitHub's stylesheet
- Syntax highlighting for fenced code blocks
- LaTeX math rendering
- Live reload when files change
- Quick Look support in Finder
- Export to PDF or HTML
- Find `⌘F`
- Window List `⌥⌘L`

### Security

- Page JavaScript disabled
- Remote images and media do load
- Links to non-Markdown files shown in Finder instead of being opened

### Not supported yet

- Mermaid diagrams
- Emoji shortcodes such as `:tada:`

## Install

You need:

- macOS 12 or later

### Homebrew

```sh
brew install --cask lachsargument/tap/leafing
```

To upgrade:

```sh
brew upgrade --cask leafing  # to upgrade
```

### Manual

- Download from
    [GitHub Release](https://github.com/lachsargument/leafing/releases/latest)
    (universal build).
- Open the `.dmg` file and drag Leafing.app to Applications.

### Gatekeeper

The prebuilt app is not notarized by Apple, so macOS may refuse to open it.
Either [build from source](#build), which avoids this, or allow the app once:

1. Open Leafing.app and dismiss the warning.
2. Go to System Settings > Privacy & Security and click "Open Anyway".

## Usage

### Open by default

To open Markdown files with Leafing by default:

1. Right-click a Markdown file in Finder.
2. Choose Get Info.
3. Pick Leafing.app under "Open with".
4. Click "Change All…".

### Preview in Finder

Open Leafing.app once. Then select a Markdown file in Finder and press the space
bar. You will see the preview. Web links do not open in the preview.

If another app still shows the preview:

1. Go to System Settings > General > Login Items & Extensions > Quick Look.
2. Turn that app off.

## Build

You need:

- macOS 12 or later
- Command Line Tools for Xcode

If you do not have the Command Line Tools, install them first:

```sh
xcode-select --install
```

Clone this repository. Compile and install:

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

Move Leafing.app to the Trash.

Also remove its settings:

```sh
defaults delete io.github.lachsargument.Leafing
```

## License

Leafing is licensed under [BSD 2-Clause](LICENSE).

Licenses of bundled third-party code are listed
in [third-party licenses](THIRD_PARTY_LICENSES.md).
