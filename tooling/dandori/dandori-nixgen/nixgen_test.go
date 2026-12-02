package nixgen

import (
	"os"
	"path/filepath"
	"strings"
	"testing"

	graph "github.com/scorsi/dandori/dandori-graph"
)

func TestGenerate(t *testing.T) {
	root := t.TempDir()
	files := map[string]string{
		"r/b.nix": "",
		"p/BUILD": `target(name = "lib", kind = "k", srcs = ["a.go"], builder = "//r:b.nix", inputs = ["nixpkgs"])
target(name = "t", kind = "k_test", srcs = ["a b.go"], deps = [":lib"], builder = "//r:b.nix", attrs = {"s": "${x}\"", "l": [1, True]})
target(name = "bare", kind = "k")`,
		"p/a.go":   "",
		"p/a b.go": "",
	}
	var names []string
	for name, content := range files {
		if err := os.MkdirAll(filepath.Join(root, filepath.Dir(name)), 0o755); err != nil {
			t.Fatal(err)
		}
		if err := os.WriteFile(filepath.Join(root, name), []byte(content), 0o644); err != nil {
			t.Fatal(err)
		}
		names = append(names, name)
	}
	g, err := graph.Load(root, names)
	if err != nil {
		t.Fatal(err)
	}
	file, err := Write(root, g)
	if err != nil {
		t.Fatal(err)
	}
	b, err := os.ReadFile(file)
	if err != nil {
		t.Fatal(err)
	}
	got := string(b)
	for _, want := range []string{
		`  "//p:bare" = throw "//p:bare has no builder";`,
		`  "//p:lib" = target "r/b.nix" {
    label = "//p:lib";
    name = "lib";
    drvName = "p-lib";
    kind = "k";
    pkg = "p";
    srcs = [ "p/a.go" ];
    deps = [ ];
    inputs = [ "nixpkgs" ];
    attrs = builtins.fromJSON "{}";
  };`,
		`    srcs = [ "p/a b.go" ];
    deps = [ self."//p:lib" ];
    inputs = [ ];
    attrs = builtins.fromJSON "{\"l\":[1,true],\"s\":\"\${x}\\\"\"}";`,
	} {
		if !strings.Contains(got, want) {
			t.Errorf("generated Nix lacks:\n%s\n--- got:\n%s", want, got)
		}
	}
	if ig, _ := os.ReadFile(filepath.Join(root, Dir, ".gitignore")); string(ig) != "*\n" {
		t.Errorf(".gitignore = %q", ig)
	}
}

func TestDrvName(t *testing.T) {
	for _, tc := range []struct{ pkg, name, want string }{
		{"dandori/dandori-graph", "dandori-graph", "dandori-graph"},
		{"genkan/internal/config", "config", "genkan-config"},
		{"kekkai/kekkai-core", "kekkai-core", "kekkai-core"},
		{"kekkai", "kekkai", "kekkai"},
		{"kekkaix", "kekkaix-a", "kekkaix-a"},
		{"kekkai/x", "kekkaix", "kekkai-kekkaix"},
		{"", "top", "top"},
	} {
		if got := drvName(tc.pkg, tc.name); got != tc.want {
			t.Errorf("drvName(%q, %q) = %q, want %q", tc.pkg, tc.name, got, tc.want)
		}
	}
}

func TestExpr(t *testing.T) {
	got := Expr("/r/dandori-out/default.nix", []string{"//a:b", "//c:d"})
	want := `let t = import "/r/dandori-out/default.nix" { }; in { "//a:b" = t."//a:b"; "//c:d" = t."//c:d"; }`
	if got != want {
		t.Fatalf("got  %s\nwant %s", got, want)
	}
}
