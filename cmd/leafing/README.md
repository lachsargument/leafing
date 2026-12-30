# Leafing Go

Open Markdown files in a web browser.

The `leafing` utility renders a Markdown file as on GitHub, using the parser
and viewer of the [Leafing](../../README.md) application. It runs on Darwin,
Linux, and BSD.

## Install

Installing `leafing` requires Go 1.24 or later and a C compiler.

```sh
go install github.com/lachsargument/leafing/cmd/leafing@latest
```

## Usage

```
leafing [-n] file
```

The `leafing` utility serves the directory of *file* and its subdirectories on
127.0.0.1, prints the address of *file* (including a random token) to the
standard output, and opens that address in the default browser. Links to other
Markdown files there open as rendered pages. The server runs until interrupted.

The options are as follows:

- `-n` Do not open a browser.

## Examples

Show `README.md` in the default browser:

```sh
leafing README.md
```

Print the address without opening a browser:

```sh
leafing -n README.md
```

## Security

- Only files in or below the directory of *file* are served.
- Requests without the random token in the address are refused.
- JavaScript in documents does not run.
- The browser loads remote images and media.
