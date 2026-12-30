// Package cmark renders GitHub Flavored Markdown with the parser of the app.
//
// cgo compiles only the C files in this directory, so the cmark sources lie
// flat here instead of in the upstream folders.
package cmark

/*
#cgo CFLAGS: -std=c11 -w -DCMARK_GFM_STATIC_DEFINE
#include <stdlib.h>
#include "../../src/markdown.c"
*/
import "C"

import (
	"errors"
	"unsafe"
)

// ToHTML renders UTF-8 Markdown. Raw HTML passes through as on GitHub, so
// the result is untrusted.
func ToHTML(text []byte) (string, error) {
	var p *C.char
	if len(text) > 0 {
		p = (*C.char)(unsafe.Pointer(&text[0]))
	}
	html := C.markdown_to_html(p, C.size_t(len(text)))
	if html == nil {
		return "", errors.New("markdown: parser could not be set up")
	}
	defer C.free(unsafe.Pointer(html))
	return C.GoString(html), nil
}
