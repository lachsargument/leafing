#include "markdown.h"

#include <cmark-gfm-core-extensions.h>
#include <cmark-gfm.h>

char *markdown_to_html(const char *text, size_t len)
{
	static const char *const names[] = {
		"table", "strikethrough", "autolink", "tagfilter", "tasklist",
	};
	const int options = CMARK_OPT_UNSAFE | CMARK_OPT_FOOTNOTES |
			    CMARK_OPT_VALIDATE_UTF8;
	cmark_parser *parser;
	cmark_node *doc;
	char *html = NULL;
	size_t i;

	cmark_gfm_core_extensions_ensure_registered();
	parser = cmark_parser_new(options);

	for (i = 0; i < sizeof(names) / sizeof(names[0]); i++) {
		cmark_syntax_extension *ext =
			cmark_find_syntax_extension(names[i]);

		if (!ext || !cmark_parser_attach_syntax_extension(parser, ext))
			goto out;
	}

	cmark_parser_feed(parser, text, len);
	doc = cmark_parser_finish(parser);
	if (doc) {
		/* tagfilter only acts if the renderer gets the list too */
		html = cmark_render_html(
			doc, options,
			cmark_parser_get_syntax_extensions(parser));
		cmark_node_free(doc);
	}
out:
	cmark_parser_free(parser);
	return html;
}
