package graph

import (
	"encoding/json"
	"maps"
	"path"
	"slices"
	"strings"
)

// lockfiles maps a lockfile to the kinds (by prefix) of the workspace it locks: every target of
// that kind under the lockfile's directory (ADR 0005). go.mod holds the module's requirements, a
// workspace's Cargo.toml the versions its crates share (a crate's own is in its srcs).
var lockfiles = map[string]string{
	"Cargo.lock":     "rust_",
	"Cargo.toml":     "rust_",
	"go.mod":         "go_",
	"go.sum":         "go_",
	"pnpm-lock.yaml": "pnpm_",
}

// Affected lists the targets reached by the changed files (repository-relative) and by the
// root flake inputs whose lock changed, plus their reverse dependencies, sorted.
func (g *Graph) Affected(changed, inputs []string) []string {
	var hit []string
	for _, f := range changed {
		hit = append(hit, g.owners[f]...)
		dir := pkgOf(f)
		for label, t := range g.Targets {
			switch {
			case path.Base(f) == "BUILD" && t.Pkg == dir,
				strings.HasSuffix(f, ".bzl") && slices.Contains(t.Loads, f),
				// shortcut: only the builder file itself, not what it imports; upgrade when a builder
				// is split in several files.
				f == t.Builder,
				lockfiles[path.Base(f)] != "" && strings.HasPrefix(t.Kind, lockfiles[path.Base(f)]) && under(t.Pkg, dir),
				// shortcut: a deleted file reaches every target of its package, since its globs
				// are no longer known; upgrade by evaluating the BUILD files at the base.
				!g.files[f] && t.Pkg == g.nearestPkg(f):
				hit = append(hit, label)
			}
		}
	}
	for label, t := range g.Targets {
		for _, in := range inputs {
			if slices.Contains(t.Inputs, in) {
				hit = append(hit, label)
			}
		}
	}
	return slices.Sorted(maps.Keys(reach(hit, func(l string) []string { return g.rdeps[l] })))
}

func under(pkg, dir string) bool {
	return dir == "" || pkg == dir || strings.HasPrefix(pkg, dir+"/")
}

type flakeLock struct {
	Root  string `json:"root"`
	Nodes map[string]struct {
		Inputs map[string]json.RawMessage `json:"inputs"`
		Locked json.RawMessage            `json:"locked"`
	} `json:"nodes"`
}

// ChangedInputs compares two flake.lock contents and lists the root inputs whose locked
// source, or that of any input they use transitively, differs. An empty lock has no input.
func ChangedInputs(base, head []byte) ([]string, error) {
	var locks [2]flakeLock
	fps := [2]map[string]string{}
	for i, data := range [][]byte{base, head} {
		if len(data) > 0 {
			if err := json.Unmarshal(data, &locks[i]); err != nil {
				return nil, err
			}
		}
		fps[i] = locks[i].rootFingerprints()
	}
	var out []string
	for name := range fps[0] {
		if _, ok := fps[1][name]; !ok {
			out = append(out, name)
		}
	}
	for name, fp := range fps[1] {
		if fps[0][name] != fp {
			out = append(out, name)
		}
	}
	slices.Sort(out)
	return out, nil
}

func (l *flakeLock) rootFingerprints() map[string]string {
	memo := map[string]string{}
	var fingerprint func(node string) string
	fingerprint = func(node string) string {
		if fp, ok := memo[node]; ok {
			return fp
		}
		memo[node] = "" // a cycle stops here
		n := l.Nodes[node]
		fp := string(n.Locked)
		for _, name := range slices.Sorted(maps.Keys(n.Inputs)) {
			fp += ";" + name + "=" + fingerprint(l.node(n.Inputs[name]))
		}
		memo[node] = fp
		return fp
	}
	out := map[string]string{}
	for name, in := range l.Nodes[l.Root].Inputs {
		out[name] = fingerprint(l.node(in))
	}
	return out
}

// node resolves an input reference: a node name, or a `follows` path from the root.
func (l *flakeLock) node(ref json.RawMessage) string {
	var name string
	if json.Unmarshal(ref, &name) == nil {
		return name
	}
	var follows []string
	_ = json.Unmarshal(ref, &follows)
	node := l.Root
	for _, step := range follows {
		node = l.node(l.Nodes[node].Inputs[step])
	}
	return node
}
