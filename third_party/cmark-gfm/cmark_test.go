package cmark

import (
	"strings"
	"testing"
)

func TestToHTML(t *testing.T) {
	tests := []struct{ in, want string }{
		{"# Title\n", "<h1>Title</h1>"},
		{"| a |\n| - |\n| b |\n", "<td>b</td>"},
		{"- [x] done\n", `type="checkbox"`},
		{"<script>alert(1)</script>\n", "&lt;script>"},
		{"", ""},
	}
	for _, test := range tests {
		got, err := ToHTML([]byte(test.in))
		if err != nil {
			t.Fatal(err)
		}
		if !strings.Contains(got, test.want) {
			t.Errorf("ToHTML(%q) = %q, want it to contain %q", test.in, got, test.want)
		}
	}
}
