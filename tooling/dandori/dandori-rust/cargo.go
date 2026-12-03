// Package rust prepares the Cargo workspaces of the graph's Rust targets (ADR 0004): it checks
// their BUILD deps agree with Cargo.toml (ADR 0003) and generates their crate graph with
// crate2nix, which resolves features per root crate as cargo does.
package rust

import (
	"bytes"
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"errors"
	"fmt"
	"maps"
	"os"
	"os/exec"
	"path"
	"path/filepath"
	"slices"
	"strings"

	graph "github.com/scorsi/dandori/dandori-graph"
)

// Dir holds the generated crate graphs, one Cargo.nix per workspace, under dandori-out.
const Dir = "dandori-out/cargo"

func isRust(t *graph.Target) bool { return strings.HasPrefix(t.Kind, "rust_") }

// Prepare checks and generates every workspace holding Rust targets. It returns each
// workspace's directory mapped to its Cargo.nix, both repository-relative.
func Prepare(root string, g *graph.Graph) (map[string]string, error) {
	out := map[string]string{}
	for _, ws := range Workspaces(root, g) {
		meta, err := metadata(filepath.Join(root, ws))
		if err != nil {
			return nil, err
		}
		if err := CheckDeps(root, ws, meta, g); err != nil {
			return nil, err
		}
		if out[ws], err = generate(root, ws); err != nil {
			return nil, err
		}
	}
	return out, nil
}

// Workspaces lists the directories with a Cargo.lock holding Rust targets, sorted.
func Workspaces(root string, g *graph.Graph) []string {
	seen := map[string]bool{}
	for _, t := range g.Targets {
		if isRust(t) {
			if ws, ok := workspaceOf(root, t.Pkg); ok {
				seen[ws] = true
			}
		}
	}
	return slices.Sorted(maps.Keys(seen))
}

// workspaceOf is the closest directory above pkg with a Cargo.lock.
func workspaceOf(root, pkg string) (string, bool) {
	for d := pkg; ; d = path.Dir(d) {
		if d == "." {
			d = ""
		}
		if _, err := os.Stat(filepath.Join(root, d, "Cargo.lock")); err == nil {
			return d, true
		}
		if d == "" {
			return "", false
		}
	}
}

// Metadata is the part of `cargo metadata --no-deps` the check reads.
type Metadata struct {
	Packages []struct {
		Name         string `json:"name"`
		ManifestPath string `json:"manifest_path"`
		Dependencies []struct {
			Name string `json:"name"`
			Kind string `json:"kind"` // "", "dev" or "build"
			Path string `json:"path"` // set for path dependencies
		} `json:"dependencies"`
	} `json:"packages"`
	WorkspaceRoot string `json:"workspace_root"`
}

func metadata(dir string) (*Metadata, error) {
	cmd := exec.Command("cargo", "metadata", "--no-deps", "--offline", "--format-version", "1")
	cmd.Dir = dir
	var stderr bytes.Buffer
	cmd.Stderr = &stderr
	o, err := cmd.Output()
	if err != nil {
		return nil, fmt.Errorf("cargo metadata in %s: %w: %s", dir, err, strings.TrimSpace(stderr.String()))
	}
	var m Metadata
	return &m, json.Unmarshal(o, &m)
}

// CheckDeps refuses a Rust target whose Rust deps differ from its crate's path dependencies:
// normal and build ones, dev ones too for a rust_test. A test may also depend on its own crate.
func CheckDeps(root, ws string, m *Metadata, g *graph.Graph) error {
	abs, err := filepath.Abs(root)
	if err != nil {
		return err
	}
	rel := func(p string) string { // an absolute path from cargo to a repository-relative one
		r, err := filepath.Rel(abs, p)
		if err != nil {
			return p
		}
		return filepath.ToSlash(r)
	}
	var errs []error
	for _, p := range m.Packages {
		crate := path.Dir(rel(p.ManifestPath))
		for _, label := range slices.Sorted(maps.Keys(g.Targets)) {
			t := g.Targets[label]
			// A lint (clippy) carries its target's deps: the target is the one checked.
			if !isRust(t) || t.Pkg != crate || strings.HasSuffix(t.Kind, "_lint") {
				continue
			}
			want := map[string]bool{}
			for _, d := range p.Dependencies {
				if d.Path != "" && (d.Kind != "dev" || t.Kind == "rust_test") {
					want[rel(d.Path)] = true
				}
			}
			got := map[string]bool{}
			for _, d := range t.Deps {
				if dep := g.Targets[d]; dep != nil && isRust(dep) && dep.Pkg != crate {
					got[dep.Pkg] = true
				}
				// A test reaches its crate's dependencies through the crate's own target.
				if dep := g.Targets[d]; dep != nil && isRust(dep) && dep.Pkg == crate && t.Kind == "rust_test" {
					for _, dd := range dep.Deps {
						if x := g.Targets[dd]; x != nil && isRust(x) && x.Pkg != crate {
							got[x.Pkg] = true
						}
					}
				}
			}
			for _, w := range slices.Sorted(maps.Keys(want)) {
				if !got[w] {
					errs = append(errs, fmt.Errorf("%s: %s/Cargo.toml depends on %s, its deps lack a Rust target there", label, crate, w))
				}
			}
			for _, x := range slices.Sorted(maps.Keys(got)) {
				if !want[x] {
					errs = append(errs, fmt.Errorf("%s: deps hold //%s, which %s/Cargo.toml does not depend on", label, x, crate))
				}
			}
		}
	}
	return errors.Join(errs...)
}

// generate writes dandori-out/cargo/<ws>/Cargo.nix with crate2nix, unless the Cargo.toml files
// and the Cargo.lock it was made from are unchanged.
func generate(root, ws string) (string, error) {
	out := path.Join(Dir, ws, "Cargo.nix")
	key, err := inputsKey(filepath.Join(root, ws))
	if err != nil {
		return "", err
	}
	keyFile := filepath.Join(root, Dir, ws, "inputs.sha256")
	if old, err := os.ReadFile(keyFile); err == nil && string(old) == key {
		if _, err := os.Stat(filepath.Join(root, out)); err == nil {
			return out, nil
		}
	}
	if err := os.MkdirAll(filepath.Join(root, Dir, ws), 0o755); err != nil {
		return "", err
	}
	cmd := exec.Command("crate2nix", "generate", "-f", filepath.Join(root, ws, "Cargo.toml"), "-o", filepath.Join(root, out))
	cmd.Dir = filepath.Join(root, ws)
	if o, err := cmd.CombinedOutput(); err != nil {
		return "", fmt.Errorf("crate2nix in %s: %w: %s", ws, err, strings.TrimSpace(string(o)))
	}
	return out, os.WriteFile(keyFile, []byte(key), 0o644)
}

// inputsKey hashes the workspace's Cargo.lock and every Cargo.toml under it.
func inputsKey(dir string) (string, error) {
	h := sha256.New()
	err := filepath.WalkDir(dir, func(p string, d os.DirEntry, err error) error {
		if err != nil {
			return err
		}
		if d.IsDir() && (d.Name() == "target" || strings.HasPrefix(d.Name(), ".")) && p != dir {
			return filepath.SkipDir
		}
		if !d.IsDir() && (d.Name() == "Cargo.toml" || d.Name() == "Cargo.lock") {
			b, err := os.ReadFile(p)
			if err != nil {
				return err
			}
			fmt.Fprintf(h, "%s %d\n", p, len(b))
			h.Write(b)
		}
		return nil
	})
	return hex.EncodeToString(h.Sum(nil)), err
}
