package main

import (
	"io"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"regexp"
	"strings"
	"testing"
)

// start serves a folder inside another one, which holds a file that must
// stay out of reach.
func start(t *testing.T) *httptest.Server {
	t.Helper()
	outer := t.TempDir()
	dir := filepath.Join(outer, "docs")
	files := map[string]string{
		"outside.md":            "# Secret\n",
		"docs/doc.md":           "# Hi\n\n<script>alert(1)</script>\n",
		"docs/picture.png":      "\x89PNG\r\n",
		"docs/page.html":        "<script>alert(1)</script>",
		"docs/sub/other.MD":     "# Other\n",
		"docs/sub/notes.txt":    "plain",
		"docs/sub/empty/.keep":  "",
		"docs/_leafing/old.css": "",
	}
	for name, text := range files {
		file := filepath.Join(outer, name)
		if err := os.MkdirAll(filepath.Dir(file), 0o755); err != nil {
			t.Fatal(err)
		}
		if err := os.WriteFile(file, []byte(text), 0o644); err != nil {
			t.Fatal(err)
		}
	}
	err := os.Symlink(filepath.Join(outer, "outside.md"), filepath.Join(dir, "link.md"))
	if err != nil {
		t.Fatal(err)
	}
	root, err := os.OpenRoot(dir)
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { root.Close() })
	s := &server{root: root, token: "TOKEN"}
	ts := httptest.NewUnstartedServer(s)
	s.host = ts.Listener.Addr().String()
	ts.Start()
	t.Cleanup(ts.Close)
	return ts
}

func get(t *testing.T, ts *httptest.Server, path, host string) (*http.Response, string) {
	t.Helper()
	req, err := http.NewRequest("GET", ts.URL+path, nil)
	if err != nil {
		t.Fatal(err)
	}
	if host != "" {
		req.Host = host
	}
	resp, err := http.DefaultClient.Do(req)
	if err != nil {
		t.Fatal(err)
	}
	defer resp.Body.Close()
	body, err := io.ReadAll(resp.Body)
	if err != nil {
		t.Fatal(err)
	}
	return resp, string(body)
}

func TestAccess(t *testing.T) {
	ts := start(t)
	port := ts.URL[strings.LastIndex(ts.URL, ":"):]
	tests := []struct {
		path, host string
		want       int
	}{
		{"/TOKEN/doc.md", "", http.StatusOK},
		{"/TOKEN/sub/other.MD", "", http.StatusOK},
		{"/TOKEN/picture.png", "", http.StatusOK},
		{"/TOKEN/_leafing/viewer.js", "", http.StatusOK},
		{"/TOKEN/doc.md", "evil.example", http.StatusForbidden},
		{"/TOKEN/doc.md", "localhost" + port, http.StatusForbidden},
		{"/doc.md", "", http.StatusNotFound},
		{"/WRONG/doc.md", "", http.StatusNotFound},
		{"/TOKEN/../outside.md", "", http.StatusNotFound},
		{"/TOKEN/sub/../../outside.md", "", http.StatusNotFound},
		{"/TOKEN/link.md", "", http.StatusNotFound},
		{"/TOKEN/", "", http.StatusNotFound},
		{"/TOKEN/sub/empty", "", http.StatusNotFound},
		{"/TOKEN/missing.md", "", http.StatusNotFound},
		{"/TOKEN/_leafing/old.css", "", http.StatusNotFound},
		{"/TOKEN/_leafing/Info.plist", "", http.StatusNotFound},
	}
	for _, test := range tests {
		resp, _ := get(t, ts, test.path, test.host)
		if resp.StatusCode != test.want {
			t.Errorf("%s with host %q: status %d, want %d",
				test.path, test.host, resp.StatusCode, test.want)
		}
	}
}

func TestPage(t *testing.T) {
	ts := start(t)
	resp, body := get(t, ts, "/TOKEN/doc.md", "")
	if got := resp.Header.Get("Content-Type"); got != "text/html; charset=utf-8" {
		t.Errorf("Content-Type = %q", got)
	}
	for _, want := range []string{"<h1>Hi</h1>", "<title>doc.md</title>"} {
		if !strings.Contains(body, want) {
			t.Errorf("page lacks %s:\n%s", want, body)
		}
	}
	if strings.Contains(body, "<script>alert") {
		t.Error("tagfilter let the document's script through")
	}
	policy := resp.Header.Get("Content-Security-Policy")
	nonce := regexp.MustCompile(`script-src 'nonce-([A-Z2-7]+)'`).FindStringSubmatch(policy)
	if nonce == nil {
		t.Fatalf("no script nonce in %q", policy)
	}
	if n := strings.Count(body, `<script nonce="`+nonce[1]+`"`); n != 4 {
		t.Errorf("%d scripts carry the nonce of the policy, want 4", n)
	}
	_, again := get(t, ts, "/TOKEN/doc.md", "")
	if strings.Contains(again, nonce[1]) {
		t.Error("two pages got the same nonce")
	}
}

func TestOtherFiles(t *testing.T) {
	ts := start(t)
	for _, name := range []string{"picture.png", "page.html", "sub/notes.txt"} {
		resp, _ := get(t, ts, "/TOKEN/"+name, "")
		policy := resp.Header.Get("Content-Security-Policy")
		if !strings.HasPrefix(policy, "sandbox;") ||
			resp.Header.Get("X-Content-Type-Options") != "nosniff" {
			t.Errorf("%s: policy %q, scripts could run", name, policy)
		}
	}
	resp, _ := get(t, ts, "/TOKEN/picture.png", "")
	if got := resp.Header.Get("Content-Type"); got != "image/png" {
		t.Errorf("picture.png: Content-Type = %q", got)
	}
}
