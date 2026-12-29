// Command leafing shows a Markdown file in the default browser

package main

import (
	"crypto/rand"
	"flag"
	"fmt"
	"html"
	"io"
	"net"
	"net/http"
	"net/url"
	"os"
	"os/exec"
	"path"
	"path/filepath"
	"runtime"
	"strings"

	"github.com/lachsargument/leafing"
	cmark "github.com/lachsargument/leafing/third_party/cmark-gfm"
)

func main() {
	noOpen := flag.Bool("n", false, "print the address without opening a browser")
	flag.Usage = func() {
		fmt.Fprintln(flag.CommandLine.Output(), "usage: leafing [-n] file.md")
		flag.PrintDefaults()
	}
	flag.Parse()
	if flag.NArg() != 1 {
		flag.Usage()
		os.Exit(2)
	}
	if err := serve(flag.Arg(0), !*noOpen); err != nil {
		fmt.Fprintln(os.Stderr, "leafing:", err)
		os.Exit(1)
	}
}

func serve(file string, open bool) error {
	abs, err := filepath.Abs(file)
	if err != nil {
		return err
	}
	info, err := os.Stat(abs)
	if err != nil {
		return err
	}
	if info.IsDir() || !isMarkdown(abs) {
		return fmt.Errorf("%s: not a Markdown file", file)
	}
	root, err := os.OpenRoot(filepath.Dir(abs))
	if err != nil {
		return err
	}
	ln, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		return err
	}
	s := &server{root: root, token: rand.Text(), host: ln.Addr().String()}
	start := "/" + s.token + "/" + filepath.Base(abs)
	addr := url.URL{Scheme: "http", Host: s.host, Path: start}
	// first and alone on its line, for programs that start this one
	fmt.Println(addr.String())
	if open {
		if err := openBrowser(addr.String()); err != nil {
			fmt.Fprintln(os.Stderr, "leafing: cannot open a browser:", err)
		}
	}
	return http.Serve(ln, s)
}

func isMarkdown(name string) bool {
	switch strings.ToLower(path.Ext(name)) {
	case ".md", ".markdown", ".mdown", ".mkd":
		return true
	}
	return false
}

func openBrowser(page string) error {
	name := "xdg-open"
	if runtime.GOOS == "darwin" {
		name = "open"
	}
	cmd := exec.Command(name, page)
	if err := cmd.Start(); err != nil {
		return err
	}
	// reaps it, which would otherwise stay a zombie while this one serves
	go cmd.Wait()
	return nil
}

// server answers only for one folder, and only to whoever knows the token,
// which is in the address it printed. Documents are untrusted.
type server struct {
	root  *os.Root
	token string
	host  string
}

const assetDir = "_leafing/"

var assets = map[string]string{
	"github-markdown.css": "resources/github-markdown.css",
	"viewer.css":          "resources/viewer.css",
	"viewer.js":           "resources/viewer.js",
	"mathjax.js":          "resources/mathjax.js",
	"highlight.min.js":    "third_party/highlight.js/highlight.min.js",
}

func (s *server) ServeHTTP(w http.ResponseWriter, r *http.Request) {
	// A web site can point a name of its own at 127.0.0.1, and its pages
	// could then read from here, if the name was not checked.
	if r.Host != s.host {
		http.Error(w, "wrong host", http.StatusForbidden)
		return
	}
	name, ok := strings.CutPrefix(r.URL.Path, "/"+s.token+"/")
	if !ok {
		http.NotFound(w, r)
		return
	}
	if asset, ok := strings.CutPrefix(name, assetDir); ok {
		if file, ok := assets[asset]; ok {
			http.ServeFileFS(w, r, leafing.Assets, file)
		} else {
			http.NotFound(w, r)
		}
		return
	}
	// The root keeps out paths with .. and links that lead outside.
	f, err := s.root.Open(name)
	if err != nil {
		http.NotFound(w, r)
		return
	}
	defer f.Close()
	info, err := f.Stat()
	if err != nil || info.IsDir() {
		http.NotFound(w, r)
		return
	}
	if !isMarkdown(name) {
		// An HTML or SVG file from the folder would otherwise run its
		// scripts here, where they could read the other files.
		w.Header().Set("Content-Security-Policy", "sandbox; default-src 'none'")
		w.Header().Set("X-Content-Type-Options", "nosniff")
		http.ServeContent(w, r, name, info.ModTime(), f)
		return
	}
	if err := s.servePage(w, f, path.Base(name)); err != nil {
		http.Error(w, err.Error(), http.StatusInternalServerError)
	}
}

func (s *server) servePage(w http.ResponseWriter, f io.Reader, title string) error {
	text, err := io.ReadAll(f)
	if err != nil {
		return err
	}
	body, err := cmark.ToHTML(text)
	if err != nil {
		return err
	}
	// Each page gets its own nonce, so only the scripts written here run,
	// not those in a document or in another file of the folder.
	nonce := rand.Text()
	w.Header().Set("Content-Security-Policy", "default-src 'none'; "+
		"script-src 'nonce-"+nonce+"'; style-src 'self' 'unsafe-inline'; "+
		"img-src * data:; media-src *; base-uri 'self'; form-action 'none'")
	w.Header().Set("Content-Type", "text/html; charset=utf-8")
	// An error here means that the browser went away.
	fmt.Fprintf(w, page, html.EscapeString(title), nonce, s.token, body)
	return nil
}

// page takes the title, the nonce, the token and the document. viewer.js
// sets the base, and talks to the app through webkit.messageHandlers.
const page = `<!doctype html>
<html>
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>%[1]s</title>
<link rel="stylesheet" href="/%[3]s/_leafing/github-markdown.css">
<link rel="stylesheet" href="/%[3]s/_leafing/viewer.css">
<base>
<script nonce="%[2]s">
// In a browser, copying goes to the clipboard, and nobody needs to hear
// about scrolling, which the app uses for its title bar.
window.webkit = {
  messageHandlers: {
    copy: {postMessage: text => navigator.clipboard.writeText(text)},
    scrolled: {postMessage() {}},
  },
};
addEventListener('DOMContentLoaded', () => {
  // the defaults of the app, from src/Settings.m
  applyStyle({BodyFonts: [], CodeFonts: [], FontSize: 16, MaxWidth: 980});
  render(document.body.innerHTML, location.href);
  // Headings get their ids only now, after the browser looked for one.
  const anchor = decodeURIComponent(location.hash.slice(1));
  if (anchor) scrollToAnchor(anchor);
});
</script>
<script nonce="%[2]s" defer src="/%[3]s/_leafing/highlight.min.js"></script>
<script nonce="%[2]s" defer src="/%[3]s/_leafing/mathjax.js"></script>
<script nonce="%[2]s" defer src="/%[3]s/_leafing/viewer.js"></script>
</head>
<body class="markdown-body">
%[4]s
</body>
</html>
`
