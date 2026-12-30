# Leafing Go

Open Markdown files in a web browser.

The `leafing` utility renders a Markdown file with GitHub's stylesheet,
using the parser and viewer of the [Leafing](../../README.md) application.
It runs on Darwin, Linux, BSD, and Windows NT.

## Install

Installing `leafing` requires Go 1.24 or later and a C compiler. On Windows NT,
the C compiler must be MinGW-w64 GCC, such as the one provided by MSYS2. To
build and install it from source:

```sh
git clone https://github.com/lachsargument/leafing.git
cd leafing
go install ./cmd/leafing
```

## Usage

```
leafing [-n] file
```

The `leafing` utility serves the directory of *file* and its subdirectories on
127.0.0.1, prints the URL for *file* (including a random token) to the standard
output, and opens that address in the default browser. Links to other Markdown
files in that directory tree open as rendered pages. The server runs until
interrupted.

The options are as follows:

- `-n` Do not open a browser.

## Examples

Open `README.md` in the default browser:

```sh
leafing README.md
```

Print the address without opening a browser:

```sh
leafing -n README.md
```

## Security

- Only files in or below the directory of *file* are served.
- Requests without a valid token in the URL are rejected.
- JavaScript in documents does not run.
- The browser still loads remote images and media.
