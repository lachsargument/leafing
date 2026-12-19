#ifndef LEAFING_MARKDOWN_H
#define LEAFING_MARKDOWN_H

#include <stddef.h>

/*
 * Render GitHub Flavored Markdown (UTF-8) to HTML. Returns a string the
 * caller must free(), or NULL if the parser could not be set up.
 *
 * Raw HTML passes through as it does on GitHub, so the result is untrusted:
 * only display it where scripts cannot run.
 */
char *markdown_to_html(const char *text, size_t len);

#endif
