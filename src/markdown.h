#ifndef LEAFING_MARKDOWN_H
#define LEAFING_MARKDOWN_H

#include <stddef.h>

/*
 * Render UTF-8 GFM to HTML; caller owns returned buffer, or NULL on failure.
 * Raw HTML passes through (aside from tagfilter), so treat output as untrusted.
 */
char *markdown_to_html(const char *text, size_t len);

#endif
