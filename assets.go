// Package leafing holds the page files that the app and the command line
// tool share, so that both render a document the same way.
package leafing

import "embed"

// Assets are the stylesheets and scripts of the viewer page.
//
//go:embed resources/github-markdown.css resources/viewer.css
//go:embed resources/viewer.js resources/mathjax.js
//go:embed third_party/highlight.js/highlight.min.js
var Assets embed.FS
