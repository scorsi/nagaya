package cargo

import (
	"encoding/json"
	"os"
	"path/filepath"
	"slices"
	"strings"
	"testing"

	graph "github.com/scorsi/dandori/dandori-graph"
)

// repo writes files under a temporary root and loads its graph.
func repo(t *testing.T, files map[string]string) (string, *graph.Graph) {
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
	g, err := graph.Load(root, names)
	if err != nil {
		t.Fatal(err)
	}
	return root, g
}

// A workspace k: core, io (uses core), app (uses io, dev-uses core).
func sample(appDeps, testDeps string) map[string]string {
	return map[string]string{
		"k/Cargo.lock": "",
		"k/core/BUILD": `target(name = "core", kind = "rust_library")`,
		"k/io/BUILD":   `target(name = "io", kind = "rust_library", deps = ["//k/core"])`,
		"k/app/BUILD": `target(name = "app", kind = "rust_binary", deps = [` + appDeps + `])
target(name = "app_test", kind = "rust_test", deps = [` + testDeps + `])`,
		"other/BUILD": `target(name = "go", kind = "go_library")`,
	}
}

func meta(t *testing.T, root string) *Metadata {
	t.Helper()
	abs := func(p string) string { return filepath.Join(root, p) }
	js, _ := json.Marshal(map[string]any{
		"workspace_root": abs("k"),
		"packages": []any{
			map[string]any{"name": "core", "manifest_path": abs("k/core/Cargo.toml"), "dependencies": []any{
				map[string]any{"name": "serde", "kind": nil},
			}},
			map[string]any{"name": "io", "manifest_path": abs("k/io/Cargo.toml"), "dependencies": []any{
				map[string]any{"name": "core", "kind": nil, "path": abs("k/core")},
			}},
			map[string]any{"name": "app", "manifest_path": abs("k/app/Cargo.toml"), "dependencies": []any{
				map[string]any{"name": "io", "kind": nil, "path": abs("k/io")},
				map[string]any{"name": "core", "kind": "dev", "path": abs("k/core")},
			}},
		},
	})
	var m Metadata
	if err := json.Unmarshal(js, &m); err != nil {
		t.Fatal(err)
	}
	return &m
}

func TestCheckDeps(t *testing.T) {
	for _, tc := range []struct {
		name, appDeps, testDeps string
		want                    []string
	}{
		{"agree", `"//k/io"`, `":app", "//k/io", "//k/core"`, nil},
		{"a test reaches its crate's deps", `"//k/io"`, `":app", "//k/core"`, nil},
		{"missing", ``, `":app", "//k/io", "//k/core"`, []string{"//k/app:app: k/app/Cargo.toml depends on k/io"}},
		{"extra", `"//k/io", "//k/core"`, `":app", "//k/io", "//k/core"`, []string{"//k/app:app: deps hold //k/core, which k/app/Cargo.toml does not depend on"}},
		{"dev deps are the test's", `"//k/io"`, `":app", "//k/io"`, []string{"//k/app:app_test: k/app/Cargo.toml depends on k/core"}},
	} {
		t.Run(tc.name, func(t *testing.T) {
			root, g := repo(t, sample(tc.appDeps, tc.testDeps))
			err := CheckDeps(root, "k", meta(t, root), g)
			if tc.want == nil {
				if err != nil {
					t.Fatal(err)
				}
				return
			}
			for _, w := range tc.want {
				if err == nil || !strings.Contains(err.Error(), w) {
					t.Errorf("error %v, want %q", err, w)
				}
			}
		})
	}
}

func TestWorkspaces(t *testing.T) {
	root, g := repo(t, sample(`"//k/io"`, `":app"`))
	if got := Workspaces(root, g); !slices.Equal(got, []string{"k"}) {
		t.Fatalf("Workspaces = %q", got)
	}
}

// generate runs crate2nix once, then again only when a Cargo.toml or the Cargo.lock changes.
func TestGenerate(t *testing.T) {
	bin := t.TempDir()
	calls := filepath.Join(bin, "calls")
	script := "#!/bin/sh\necho \"$@\" >> " + calls + "\nwhile [ \"$1\" != -o ]; do shift; done\necho '{ }' > \"$2\"\n"
	if err := os.WriteFile(filepath.Join(bin, "crate2nix"), []byte(script), 0o755); err != nil {
		t.Fatal(err)
	}
	t.Setenv("PATH", bin+string(os.PathListSeparator)+os.Getenv("PATH"))
	root, _ := repo(t, map[string]string{"k/Cargo.lock": "a", "k/Cargo.toml": "", "k/core/Cargo.toml": "", "k/core/src/lib.rs": ""})
	run := func() int {
		t.Helper()
		out, err := generate(root, "k")
		if err != nil || out != "dandori-out/cargo/k/Cargo.nix" {
			t.Fatalf("generate = %q, %v", out, err)
		}
		b, _ := os.ReadFile(calls)
		return strings.Count(string(b), "\n")
	}
	if n := run(); n != 1 {
		t.Fatalf("%d crate2nix runs", n)
	}
	os.WriteFile(filepath.Join(root, "k/core/src/lib.rs"), []byte("// edit"), 0o644)
	if n := run(); n != 1 {
		t.Fatal("a source edit regenerated the crate graph")
	}
	os.WriteFile(filepath.Join(root, "k/core/Cargo.toml"), []byte("[dependencies]"), 0o644)
	if n := run(); n != 2 {
		t.Fatal("a Cargo.toml edit did not regenerate the crate graph")
	}
	os.WriteFile(filepath.Join(root, "k/Cargo.lock"), []byte("b"), 0o644)
	if n := run(); n != 3 {
		t.Fatal("a Cargo.lock edit did not regenerate the crate graph")
	}
}
