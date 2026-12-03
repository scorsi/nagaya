package main

import (
	"bytes"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"testing"
)

const lock = `{"root": "root", "version": 7, "nodes": {
  "root": {"inputs": {"nixpkgs": "nixpkgs", "crane": "crane"}},
  "nixpkgs": {"locked": {"rev": "a"}},
  "crane": {"locked": {"rev": "c"}}
}}`

// gitRepo creates a repository on main with one commit of files.
func gitRepo(t *testing.T, files map[string]string) string {
	t.Helper()
	root := t.TempDir()
	write(t, root, files)
	for _, args := range [][]string{
		{"init", "-q", "-b", "main"},
		{"add", "-A"},
		{"-c", "user.name=t", "-c", "user.email=t@t", "-c", "commit.gpgsign=false", "commit", "-q", "-m", "init"},
	} {
		if out, err := exec.Command("git", append([]string{"-C", root}, args...)...).CombinedOutput(); err != nil {
			t.Fatalf("git %v: %v: %s", args, err, out)
		}
	}
	return root
}

func write(t *testing.T, root string, files map[string]string) {
	t.Helper()
	for name, content := range files {
		p := filepath.Join(root, name)
		if err := os.MkdirAll(filepath.Dir(p), 0o755); err != nil {
			t.Fatal(err)
		}
		if err := os.WriteFile(p, []byte(content), 0o644); err != nil {
			t.Fatal(err)
		}
	}
}

func dandori(t *testing.T, dir string, args ...string) (string, error) {
	t.Helper()
	var out bytes.Buffer
	err := run(args, dir, &out)
	return out.String(), err
}

func sample() map[string]string {
	return map[string]string{
		"flake.lock": lock,
		"README.md":  "",
		"rules/r.bzl": `def lib(name, srcs, deps = []):
    target(name = name, kind = "go_library", srcs = srcs, deps = deps, inputs = ["nixpkgs"])
`,
		"p/BUILD": `load("//rules:r.bzl", "lib")

lib(
    name = "a",
    srcs = ["a.go"],
)

lib(
    name = "b",
    srcs = ["b.go"],
    deps = [":a"],
)
`,
		"p/a.go":      "",
		"p/b.go":      "",
		"p/ignored.o": "",
		".gitignore":  "*.o\n",
	}
}

func TestAffected(t *testing.T) {
	root := gitRepo(t, sample())
	for _, tc := range []struct {
		name  string
		files map[string]string
		want  string
	}{
		{"no change", nil, ""},
		{"a README", map[string]string{"README.md": "x"}, ""},
		{"an ignored file", map[string]string{"p/ignored.o": "x"}, ""},
		{"a source", map[string]string{"p/a.go": "x"}, "//p:a\n//p:b\n"},
		{"an untracked file in a package", map[string]string{"p/new.go": ""}, ""},
		{"a flake input the targets use", map[string]string{"flake.lock": strings.Replace(lock, `"a"`, `"z"`, 1)}, "//p:a\n//p:b\n"},
		{"a flake input they don't", map[string]string{"flake.lock": strings.Replace(lock, `"c"`, `"z"`, 1)}, ""},
	} {
		t.Run(tc.name, func(t *testing.T) {
			write(t, root, tc.files)
			t.Cleanup(func() {
				exec.Command("git", "-C", root, "checkout", "-q", ".").Run()
				exec.Command("git", "-C", root, "clean", "-qf").Run()
			})
			got, err := dandori(t, root, "affected")
			if err != nil || got != tc.want {
				t.Fatalf("affected = %q, %v; want %q", got, err, tc.want)
			}
		})
	}

	// An explicit base, and a deleted source.
	if err := os.Remove(filepath.Join(root, "p/b.go")); err != nil {
		t.Fatal(err)
	}
	write(t, root, map[string]string{"p/BUILD": `load("//rules:r.bzl", "lib")

lib(
    name = "a",
    srcs = ["a.go"],
)
`})
	got, err := dandori(t, root, "affected", "HEAD")
	if err != nil || got != "//p:a\n" {
		t.Fatalf("affected HEAD = %q, %v", got, err)
	}
}

func TestQuery(t *testing.T) {
	root := gitRepo(t, sample())
	p := filepath.Join(root, "p")
	for _, tc := range []struct {
		args []string
		dir  string
		want string
	}{
		{[]string{"query", "deps", "//p:b"}, root, "//p:a\n"},
		{[]string{"query", "deps", ":b"}, p, "//p:a\n"},
		{[]string{"query", "rdeps", "//p:a"}, root, "//p:b\n"},
		{[]string{"query", "owner", "p/a.go"}, root, "//p:a\n"},
		{[]string{"query", "owner", "b.go"}, p, "//p:b\n"},
		{[]string{"query", "owner", "README.md"}, root, ""},
	} {
		got, err := dandori(t, tc.dir, tc.args...)
		if err != nil || got != tc.want {
			t.Errorf("%v in %s = %q, %v; want %q", tc.args, tc.dir, got, err, tc.want)
		}
	}
	if _, err := dandori(t, root, "query", "deps", "//p:nope"); err == nil {
		t.Error("query of an unknown target succeeded")
	}
	if _, err := dandori(t, root, "query", "what", "//p:a"); err == nil || !strings.Contains(err.Error(), "usage") {
		t.Errorf("unknown query: %v", err)
	}
}

func TestFmt(t *testing.T) {
	root := gitRepo(t, sample())
	if out, err := dandori(t, root, "fmt", "--check"); err != nil || out != "" {
		t.Fatalf("fmt --check on formatted files = %q, %v", out, err)
	}
	messy := `lib(name="c",srcs=["a.go"])`
	write(t, root, map[string]string{"q/BUILD": messy})
	out, err := dandori(t, root, "fmt", "--check")
	if err == nil || out != "q/BUILD\n" {
		t.Fatalf("fmt --check = %q, %v", out, err)
	}
	if b, _ := os.ReadFile(filepath.Join(root, "q/BUILD")); string(b) != messy {
		t.Fatal("fmt --check rewrote the file")
	}
	if _, err := dandori(t, filepath.Join(root, "q"), "fmt", "BUILD"); err != nil {
		t.Fatal(err)
	}
	b, _ := os.ReadFile(filepath.Join(root, "q/BUILD"))
	if want := "lib(\n    name = \"c\",\n    srcs = [\"a.go\"],\n)\n"; string(b) != want {
		t.Fatalf("formatted:\n%s\nwant:\n%s", b, want)
	}
}

func TestFmtLanguages(t *testing.T) {
	files := sample()
	// A formatter upper-casing .txt files, with no tool to build.
	files["rules/r.bzl"] += `
def txt(name, srcs):
    target(name = name, kind = "fmt_lint", srcs = srcs, attrs = {
        "check": "for f; do [ \"$(tr a-z A-Z < $f)\" = \"$(cat $f)\" ] || { echo $f; exit 1; }; done",
        "fix": "for f; do tr a-z A-Z < $f > $f.new; mv $f.new $f; done",
        "tools": [],
    })
`
	files["t/BUILD"] = "load(\"//rules:r.bzl\", \"txt\")\n\ntxt(\n    name = \"t-fmt\",\n    srcs = [\n        \"a.txt\",\n        \"b.txt\",\n    ],\n)\n"
	files["t/a.txt"] = "a"
	files["t/b.txt"] = "b"
	root := gitRepo(t, files)
	read := func(f string) string { b, _ := os.ReadFile(filepath.Join(root, f)); return string(b) }
	if out, err := dandori(t, root, "fmt", "--check"); err == nil || out != "t/a.txt\n" {
		t.Fatalf("fmt --check = %q, %v", out, err)
	}
	if _, err := dandori(t, filepath.Join(root, "t"), "fmt", "b.txt"); err != nil || read("t/a.txt") != "a" || read("t/b.txt") != "B" {
		t.Fatalf("fmt b.txt: %v, a.txt %q, b.txt %q", err, read("t/a.txt"), read("t/b.txt"))
	}
	if _, err := dandori(t, root, "fmt"); err != nil || read("t/a.txt") != "A" {
		t.Fatalf("fmt: %v, a.txt %q", err, read("t/a.txt"))
	}
	if out, err := dandori(t, root, "fmt", "--check"); err != nil || out != "" {
		t.Fatalf("fmt --check after fmt = %q, %v", out, err)
	}
}
