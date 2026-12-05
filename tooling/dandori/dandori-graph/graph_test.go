package graph

import (
	"fmt"
	"os"
	"path/filepath"
	"slices"
	"strings"
	"testing"
)

const goRules = `
def go_library(name, srcs, deps = [], visibility = None):
    target(name = name, kind = "go_library", srcs = srcs, deps = deps, visibility = visibility, inputs = ["nixpkgs"])

def go_test(name, srcs, deps = []):
    target(name = name, kind = "go_test", srcs = srcs, deps = deps, inputs = ["nixpkgs"],
           builder = "//rules:go.nix", attrs = {"tools": ("git",), "n": 1, "b": True, "x": None})
`

// repo writes files into a temporary repository and loads it.
func repo(t *testing.T, files map[string]string) (*Graph, error) {
	t.Helper()
	root := t.TempDir()
	var names []string
	for name, content := range files {
		p := filepath.Join(root, name)
		if err := os.MkdirAll(filepath.Dir(p), 0o755); err != nil {
			t.Fatal(err)
		}
		if err := os.WriteFile(p, []byte(content), 0o644); err != nil {
			t.Fatal(err)
		}
		names = append(names, name)
	}
	return Load(root, names)
}

func mustRepo(t *testing.T, files map[string]string) *Graph {
	t.Helper()
	g, err := repo(t, files)
	if err != nil {
		t.Fatal(err)
	}
	return g
}

func wantErr(t *testing.T, err error, substr string) {
	t.Helper()
	if err == nil || !strings.Contains(err.Error(), substr) {
		t.Fatalf("error %v, want one containing %q", err, substr)
	}
}

func equal(t *testing.T, got, want []string) {
	t.Helper()
	if !slices.Equal(got, want) {
		t.Fatalf("got %q, want %q", got, want)
	}
}

// sample: //p/lib <- //p/app, //p/lib <- //p/lib:lib_test, a rule file and a README.
func sample() map[string]string {
	return map[string]string{
		"rules/go.bzl": goRules,
		"rules/go.nix": "",
		"p/go.mod":     "",
		"p/go.sum":     "",
		"p/README.md":  "",
		"p/lib/BUILD": `load("//rules:go.bzl", "go_library", "go_test")
go_library(name = "lib", srcs = glob(["*.go"], exclude = ["*_test.go"]))
go_test(name = "lib_test", srcs = glob(["*_test.go"]), deps = [":lib"])
`,
		"p/lib/a.go":      "",
		"p/lib/a_test.go": "",
		"p/app/BUILD": `load("//rules:go.bzl", "go_library")
target(name = "app", kind = "go_binary", srcs = ["main.go"], deps = ["//p/lib"])
`,
		"p/app/main.go": "",
	}
}

func TestLoad(t *testing.T) {
	g := mustRepo(t, sample())
	lib := g.Targets["//p/lib:lib"]
	if lib == nil || lib.Kind != "go_library" || lib.Pkg != "p/lib" {
		t.Fatalf("//p/lib:lib = %+v", lib)
	}
	equal(t, lib.Srcs, []string{"p/lib/a.go"})
	equal(t, lib.Visibility, []string{"//p/..."})
	equal(t, lib.Inputs, []string{"nixpkgs"})
	equal(t, lib.Loads, []string{"rules/go.bzl"})
	equal(t, g.Targets["//p/lib:lib_test"].Deps, []string{"//p/lib:lib"})
	test := g.Targets["//p/lib:lib_test"]
	if test.Builder != "rules/go.nix" || fmt.Sprint(test.Attrs) != "map[b:true n:1 tools:[git] x:<nil>]" {
		t.Fatalf("builder %q, attrs %v", test.Builder, test.Attrs)
	}
	equal(t, g.Targets["//p/app:app"].Deps, []string{"//p/lib:lib"})
}

func TestLoadErrors(t *testing.T) {
	for _, tc := range []struct{ name, build, want string }{
		{"missing src", `target(name = "a", kind = "k", srcs = ["nope.go"])`, `no file "nope.go"`},
		{"escaping src", `target(name = "a", kind = "k", srcs = ["../x/a.go"])`, `no file "../x/a.go"`},
		{"unknown dep", `target(name = "a", kind = "k", deps = [":b"])`, "unknown dependency //x:b"},
		{"duplicate", `target(name = "a", kind = "k")
target(name = "a", kind = "k")`, "defined twice"},
		{"bad label", `target(name = "a", kind = "k", deps = ["b"])`, `bad label "b"`},
		{"cycle", `target(name = "a", kind = "k", deps = [":b"])
target(name = "b", kind = "k", deps = [":a"])`, "dependency cycle: //x:a -> //x:b -> //x:a"},
		{"bad glob", `glob(["["])`, "bad pattern"},
		{"bad visibility", `target(name = "a", kind = "k", visibility = ["x"])`, "neither public"},
		{"bad load", `load("rules.bzl", "r")`, "want //<dir>:<file>.bzl"},
		{"missing builder", `target(name = "a", kind = "k", builder = "//x:b.nix")`, `builder: no file "//x:b.nix"`},
		{"bad attrs", `target(name = "a", kind = "k", attrs = {"f": len})`, "attrs: builtin_function_or_method values"},
		{"bad attrs key", `target(name = "a", kind = "k", attrs = {1: 2})`, "attrs: dict key 1"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			_, err := repo(t, map[string]string{"x/BUILD": tc.build, "x/a.go": ""})
			wantErr(t, err, tc.want)
		})
	}
}

func TestStarFiles(t *testing.T) {
	_, err := repo(t, map[string]string{
		"rules/a.bzl": `load("//rules:b.bzl", "b")`,
		"rules/b.bzl": `load("//rules:a.bzl", "a")`,
		"x/BUILD":     `load("//rules:a.bzl", "a")`,
	})
	wantErr(t, err, "load cycle")

	_, err = repo(t, map[string]string{
		"rules/a.bzl": `target(name = "a", kind = "k")`,
		"x/BUILD":     `load("//rules:a.bzl", "a")`,
	})
	wantErr(t, err, "only callable while a BUILD file is evaluated")

	// The primitive's stubs never run: loading them gives the builtins.
	g := mustRepo(t, map[string]string{
		"tooling/dandori/rules/primitive.bzl": `fail("ran")`,
		"rules/p.bzl":                         "load(\"//tooling/dandori/rules:primitive.bzl\", \"glob\", \"target\")\ndef p(name):\n    target(name = name, kind = \"k\", srcs = glob([\"*.go\"]))",
		"x/BUILD":                             "load(\"//rules:p.bzl\", \"p\")\np(\"t\")",
		"x/a.go":                              "",
	})
	equal(t, g.Targets["//x:t"].Srcs, []string{"x/a.go"})
	equal(t, g.Targets["//x:t"].Loads, []string{"rules/p.bzl", "tooling/dandori/rules/primitive.bzl"})

	// Loads are transitive.
	g = mustRepo(t, map[string]string{
		"rules/a.bzl": "load(\"//rules:b.bzl\", \"b\")\na = b",
		"rules/b.bzl": "def b(name):\n    target(name = name, kind = \"k\")",
		"x/BUILD":     "load(\"//rules:a.bzl\", \"a\")\na(\"t\")",
	})
	equal(t, g.Targets["//x:t"].Loads, []string{"rules/a.bzl", "rules/b.bzl"})
}

func TestVisibility(t *testing.T) {
	files := func(vis string) map[string]string {
		return map[string]string{
			"p/lib/BUILD": `target(name = "lib", kind = "k", visibility = ` + vis + `)`,
			"p/a/BUILD":   `target(name = "a", kind = "k", deps = ["//p/lib"])`,
			"q/BUILD":     `target(name = "q", kind = "k", deps = ["//p/lib"])`,
		}
	}
	// The default is the product: //p/a may use it, //q may not.
	_, err := repo(t, files("None"))
	wantErr(t, err, "//q:q: //p/lib:lib is not visible from //q")
	if strings.Contains(err.Error(), "//p/a:a") {
		t.Fatalf("//p/a:a refused: %v", err)
	}
	mustRepo(t, files(`["public"]`))
	mustRepo(t, files(`["//q", "//p/a"]`))
	_, err = repo(t, files(`["//p/lib"]`))
	wantErr(t, err, "//p/a:a: //p/lib:lib is not visible from //p/a")
}

func TestDefaultVisibility(t *testing.T) {
	// A product under a group (domains/, libraries/, tooling/) is the directory below it, so two
	// products of one domain do not see each other by default; elsewhere it is the top-level one.
	// The visibility is a label prefix: the product's directory.
	for _, c := range []struct{ pkg, product string }{
		{"domains/network/kekkai/proto", "domains/network/kekkai"},
		{"domains/observability/hikyaku/tests/common", "domains/observability/hikyaku"},
		{"libraries/nuri", "libraries/nuri"},
		{"tooling/dandori/rules", "tooling/dandori"},
		{"tooling/nix", "tooling/nix"},
		{"kajiba/kajiba-core", "kajiba"},
		{"q", "q"},
		{"", ""},
	} {
		if got := Product(c.pkg); got != c.product {
			t.Errorf("Product(%q) = %q, want %q", c.pkg, got, c.product)
		}
	}
	g := mustRepo(t, map[string]string{
		"domains/network/kekkai/BUILD": `target(name = "k", kind = "k")`,
		"domains/network/hanko/BUILD":  `target(name = "h", kind = "k")`,
		"kajiba/BUILD":                 `target(name = "j", kind = "k")`,
	})
	equal(t, g.Targets["//domains/network/kekkai:k"].Visibility, []string{"//domains/network/kekkai/..."})
	equal(t, g.Targets["//domains/network/hanko:h"].Visibility, []string{"//domains/network/hanko/..."})
	equal(t, g.Targets["//kajiba:j"].Visibility, []string{"//kajiba/..."})
	_, err := repo(t, map[string]string{
		"domains/network/kekkai/BUILD": `target(name = "kekkai", kind = "k")`,
		"domains/network/hanko/BUILD":  `target(name = "h", kind = "k", deps = ["//domains/network/kekkai"])`,
	})
	wantErr(t, err, "is not visible")
}

func TestGlob(t *testing.T) {
	g := mustRepo(t, map[string]string{
		"x/BUILD":           `target(name = "all", kind = "k", srcs = glob(["**/*.go"], exclude = ["**/gen_*"]))`,
		"x/a.go":            "",
		"x/gen_a.go":        "",
		"x/d/b.go":          "",
		"x/d/e/c.go":        "",
		"x/d/e/c.txt":       "",
		"x/sub/BUILD":       "",
		"x/sub/owned.go":    "",
		"x/sub/deep/sub.go": "",
		"y.go":              "",
	})
	// Files of the subpackage x/sub belong to it, not to //x.
	equal(t, g.Targets["//x:all"].Srcs, []string{"x/a.go", "x/d/b.go", "x/d/e/c.go"})

	for _, tc := range []struct {
		pattern, name string
		want          bool
	}{
		{"*.go", "a.go", true},
		{"*.go", "d/a.go", false},
		{"**", "d/e/a.go", true},
		{"d/**/a.go", "d/a.go", true},
		{"d/**/a.go", "d/e/f/a.go", true},
		{"d/**/a.go", "x/a.go", false},
		{"?.go", "ab.go", false},
	} {
		if got := matchAny([]string{tc.pattern}, tc.name); got != tc.want {
			t.Errorf("match(%q, %q) = %v", tc.pattern, tc.name, got)
		}
	}
}

func TestQuery(t *testing.T) {
	g := mustRepo(t, sample())
	deps, err := g.Deps("//p/app:app")
	if err != nil {
		t.Fatal(err)
	}
	equal(t, deps, []string{"//p/lib:lib"})
	rdeps, _ := g.Rdeps("//p/lib:lib")
	equal(t, rdeps, []string{"//p/app:app", "//p/lib:lib_test"})
	equal(t, g.Owner("p/lib/a_test.go"), []string{"//p/lib:lib_test"})
	equal(t, g.Owner("p/README.md"), nil)
	_, err = g.Deps("//p:nope")
	wantErr(t, err, "no target //p:nope")
}

func TestResolve(t *testing.T) {
	for in, want := range map[string]string{
		":a":         "//p/q:a",
		"//p/q":      "//p/q:q",
		"//p/q:a":    "//p/q:a",
		"//p/q:a/b":  "",
		"//../q:a":   "",
		"//p/q/:a":   "",
		"a":          "",
		":":          "",
		"//p/./q:a":  "",
		"//p/q:.":    "",
		"///p:a":     "",
		"//:toplevl": "//:toplevl",
	} {
		got, err := Resolve(in, "p/q")
		if got != want || (err == nil) != (want != "") {
			t.Errorf("Resolve(%q) = %q, %v; want %q", in, got, err, want)
		}
	}
}
