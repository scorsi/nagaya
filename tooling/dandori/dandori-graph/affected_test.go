package graph

import (
	"strings"
	"testing"
)

func TestAffected(t *testing.T) {
	files := sample()
	files["q/BUILD"] = `target(name = "rs", kind = "rust_library", srcs = ["lib.rs"])
target(name = "q", kind = "go_library", srcs = ["q.go"])`
	files["q/lib.rs"] = ""
	files["q/q.go"] = ""
	files["Cargo.lock"] = ""
	g := mustRepo(t, files)

	all := []string{"//p/app:app", "//p/lib:lib", "//p/lib:lib_test"}
	for _, tc := range []struct {
		name            string
		changed, inputs []string
		want            []string
	}{
		{"nothing", nil, nil, nil},
		{"outside any target", []string{"p/README.md", "docs/adr/0001.md"}, nil, nil},
		{"a source and its rdeps", []string{"p/lib/a.go"}, nil, all},
		{"a test source", []string{"p/lib/a_test.go"}, nil, []string{"//p/lib:lib_test"}},
		{"a BUILD file", []string{"p/app/BUILD"}, nil, []string{"//p/app:app"}},
		{"a rule file", []string{"rules/go.bzl"}, nil, all},
		{"a builder", []string{"rules/go.nix"}, nil, []string{"//p/lib:lib_test"}},
		{"go.sum: the go targets of its module", []string{"p/go.sum"}, nil, all},
		{"root Cargo.lock: rust targets only", []string{"Cargo.lock"}, nil, []string{"//q:rs"}},
		{"root Cargo.toml: rust targets only", []string{"Cargo.toml"}, nil, []string{"//q:rs"}},
		{"pnpm lock without pnpm targets", []string{"pnpm-lock.yaml"}, nil, nil},
		{"a deleted file: its package", []string{"p/app/gone.go"}, nil, []string{"//p/app:app"}},
		{"a deleted file outside packages", []string{"gone.go"}, nil, nil},
		{"a flake input the targets use", nil, []string{"nixpkgs"}, all},
		{"a flake input nobody uses", nil, []string{"crane"}, nil},
	} {
		t.Run(tc.name, func(t *testing.T) {
			equal(t, g.Affected(tc.changed, tc.inputs), tc.want)
		})
	}
}

func TestChangedInputs(t *testing.T) {
	base := `{"root": "root", "version": 7, "nodes": {
	  "root": {"inputs": {"nixpkgs": "nixpkgs", "crane": "crane", "tool": "tool"}},
	  "nixpkgs": {"locked": {"rev": "a"}},
	  "crane": {"locked": {"rev": "c"}},
	  "tool": {"inputs": {"nixpkgs": ["nixpkgs"]}, "locked": {"path": "./tool"}}
	}}`
	for _, tc := range []struct {
		name, head string
		want       []string
	}{
		{"same", base, nil},
		// tool follows nixpkgs, so it changes with it.
		{"nixpkgs bumped", replace(base, `"rev": "a"`, `"rev": "b"`), []string{"nixpkgs", "tool"}},
		{"crane bumped", replace(base, `"rev": "c"`, `"rev": "d"`), []string{"crane"}},
		{"input removed", replace(base, `, "crane": "crane"`, ``), []string{"crane"}},
		{"no lock", "", []string{"crane", "nixpkgs", "tool"}},
	} {
		t.Run(tc.name, func(t *testing.T) {
			got, err := ChangedInputs([]byte(base), []byte(tc.head))
			if err != nil {
				t.Fatal(err)
			}
			equal(t, got, tc.want)
		})
	}
	if _, err := ChangedInputs([]byte("{"), nil); err == nil {
		t.Fatal("a broken lock was accepted")
	}
}

func replace(s, old, new string) string {
	if !strings.Contains(s, old) {
		panic("no " + old)
	}
	return strings.Replace(s, old, new, 1)
}
