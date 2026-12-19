#include "markdown.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static int failures;

static void expect(const char *md, const char *want)
{
	char *html = markdown_to_html(md, strlen(md));

	if (!html || !strstr(html, want)) {
		fprintf(stderr, "FAIL: %s\n  want: %s\n  got:  %s\n", md, want,
			html ? html : "(null)");
		failures++;
	}
	free(html);
}

int main(void)
{
	expect("| a | b |\n|---|--:|\n| 1 | 2 |\n",
	       "<td align=\"right\">2</td>");
	expect("- [x] done\n", "type=\"checkbox\" checked");
	expect("~~gone~~", "<del>gone</del>");
	expect("see https://example.com now",
	       "<a href=\"https://example.com\"");
	expect("a[^1]\n\n[^1]: note\n", "data-footnote-ref");
	expect("```c\nint x;\n```\n", "<code class=\"language-c\">");
	expect("<details><summary>s</summary></details>", "<details>");
	expect("a <script>x</script>", "&lt;script>");
	expect("中文 **粗体**", "<strong>粗体</strong>");
	expect("", "");

	if (!failures)
		puts("markdown: ok");
	return failures != 0;
}
