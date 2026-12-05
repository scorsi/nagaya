// Package graph reads the BUILD files of the repository into a graph of targets (ADR 0003).
package graph

import (
	"errors"
	"fmt"
	"os"
	"path"
	"path/filepath"
	"slices"
	"strings"

	"go.starlark.net/starlark"
	"go.starlark.net/syntax"
)

// Target is the primitive every rule ends in.
type Target struct {
	Label      string // //<pkg>:<name>
	Pkg        string // directory of its BUILD file, relative to the repository root
	Kind       string
	Srcs       []string       // repository-relative files
	Deps       []string       // labels
	Visibility []string       // "public", "//<pkg>" or "//<pkg>/..."
	Inputs     []string       // root flake inputs the target uses (its toolchains)
	Builder    string         // .nix file turning the target into a derivation (ADR 0004)
	Attrs      map[string]any // rule-specific values passed to the builder, JSON-like
	Loads      []string       // .bzl files its BUILD file loads, transitively
}

// Primitive declares target() and glob() for the tooling (starpls): loading it gives dandori's
// builtins, its stub bodies never run. They are predeclared as well.
const Primitive = "tooling/dandori/rules/primitive.bzl"

// Graph is every target of the repository.
type Graph struct {
	Targets map[string]*Target
	files   map[string]bool
	pkgs    map[string]bool
	owners  map[string][]string // file -> labels of the targets listing it in srcs
	rdeps   map[string][]string
}

type module struct {
	globals starlark.StringDict
	loads   []string
	err     error
}

type loader struct {
	root     string
	g        *Graph
	modules  map[string]*module // nil while being loaded
	builtins starlark.StringDict
}

// buildFile is the thread-local state of a BUILD file under evaluation.
type buildFile struct {
	pkg   string
	loads *[]string
}

// Load evaluates every BUILD file among files (repository-relative, slash-separated, the
// files present in the working tree) and checks the resulting graph.
func Load(root string, files []string) (*Graph, error) {
	g := &Graph{Targets: map[string]*Target{}, files: map[string]bool{}, pkgs: map[string]bool{}, owners: map[string][]string{}, rdeps: map[string][]string{}}
	var builds []string
	for _, f := range files {
		g.files[f] = true
		if path.Base(f) == "BUILD" {
			builds = append(builds, f)
			g.pkgs[pkgOf(f)] = true
		}
	}
	slices.Sort(builds)
	l := &loader{root: root, g: g, modules: map[string]*module{}}
	l.builtins = starlark.StringDict{
		"target": starlark.NewBuiltin("target", l.target),
		"glob":   starlark.NewBuiltin("glob", l.glob),
	}
	var errs []error
	for _, b := range builds {
		var loads []string
		th := l.thread(b, &loads)
		th.SetLocal("build", &buildFile{pkg: pkgOf(b), loads: &loads})
		if err := l.exec(th, b); err != nil {
			errs = append(errs, err)
		}
	}
	if len(errs) > 0 {
		return nil, errors.Join(errs...)
	}
	return g, g.check()
}

func pkgOf(file string) string {
	if d := path.Dir(file); d != "." {
		return d
	}
	return ""
}

func (l *loader) thread(name string, loads *[]string) *starlark.Thread {
	return &starlark.Thread{Name: name, Load: func(_ *starlark.Thread, label string) (starlark.StringDict, error) {
		file, err := fileOf(label, ".bzl")
		if err != nil {
			return nil, err
		}
		if file == Primitive {
			*loads = append(*loads, file)
			return l.builtins, nil
		}
		m, err := l.module(file)
		if err != nil {
			return nil, err
		}
		*loads = append(*loads, file)
		*loads = append(*loads, m.loads...)
		return m.globals, nil
	}}
}

func (l *loader) exec(th *starlark.Thread, file string) error {
	src, err := os.ReadFile(filepath.Join(l.root, file))
	if err != nil {
		return err
	}
	_, err = starlark.ExecFileOptions(&syntax.FileOptions{}, th, file, src, l.builtins)
	return err
}

func (l *loader) module(file string) (*module, error) {
	if m, ok := l.modules[file]; ok {
		if m == nil {
			return nil, fmt.Errorf("load cycle through %s", file)
		}
		return m, m.err
	}
	l.modules[file] = nil
	m := &module{}
	src, err := os.ReadFile(filepath.Join(l.root, file))
	if err == nil {
		m.globals, err = starlark.ExecFileOptions(&syntax.FileOptions{}, l.thread(file, &m.loads), file, src, l.builtins)
	}
	m.err = err
	l.modules[file] = m
	return m, err
}

// fileOf maps a file label, //<dir>:<file><ext>, to its repository-relative file.
func fileOf(label, ext string) (string, error) {
	dir, name, ok := strings.Cut(strings.TrimPrefix(label, "//"), ":")
	if !ok || !strings.HasPrefix(label, "//") || !strings.HasSuffix(name, ext) {
		return "", fmt.Errorf("%q: want //<dir>:<file>%s", label, ext)
	}
	return path.Join(dir, name), nil
}

// resolve turns //<pkg>:<name>, //<pkg> (the name is the directory's) or :<name> (in pkg)
// into a full label.
func resolve(label, pkg string) (string, error) {
	switch {
	case strings.HasPrefix(label, ":") && validName(label[1:]):
		return "//" + pkg + label, nil
	case strings.HasPrefix(label, "//"):
		p, name, ok := strings.Cut(label[2:], ":")
		if !ok {
			name = path.Base(p)
		}
		if (p == "" || p == path.Clean(p) && !strings.HasPrefix(p, ".") && !path.IsAbs(p)) && validName(name) {
			return "//" + p + ":" + name, nil
		}
	}
	return "", fmt.Errorf("bad label %q", label)
}

func validName(name string) bool {
	return name != "" && name != "." && !strings.ContainsAny(name, ":/")
}

func (l *loader) current(th *starlark.Thread, b *starlark.Builtin) (*buildFile, error) {
	if bf, _ := th.Local("build").(*buildFile); bf != nil {
		return bf, nil
	}
	return nil, fmt.Errorf("%s: only callable while a BUILD file is evaluated", b.Name())
}

func (l *loader) target(th *starlark.Thread, b *starlark.Builtin, args starlark.Tuple, kwargs []starlark.Tuple) (starlark.Value, error) {
	bf, err := l.current(th, b)
	if err != nil {
		return nil, err
	}
	var name, kind string
	var builder string
	var srcs, deps, inputs *starlark.List
	var attrs *starlark.Dict
	var visibility starlark.Value = starlark.None
	if err := starlark.UnpackArgs(b.Name(), args, kwargs, "name", &name, "kind", &kind,
		"srcs?", &srcs, "deps?", &deps, "visibility?", &visibility, "inputs?", &inputs, "builder?", &builder, "attrs?", &attrs); err != nil {
		return nil, err
	}
	if !validName(name) {
		return nil, fmt.Errorf("target: bad name %q", name)
	}
	t := &Target{Label: "//" + bf.pkg + ":" + name, Pkg: bf.pkg, Kind: kind, Loads: *bf.loads}
	if _, dup := l.g.Targets[t.Label]; dup {
		return nil, fmt.Errorf("%s: defined twice", t.Label)
	}
	rel, err := stringList(srcs)
	if err != nil {
		return nil, fmt.Errorf("%s: srcs: %w", t.Label, err)
	}
	for _, s := range rel {
		f := path.Join(bf.pkg, s)
		if s != path.Clean(s) || strings.HasPrefix(s, "..") || path.IsAbs(s) || !l.g.files[f] {
			return nil, fmt.Errorf("%s: srcs: no file %q in %s", t.Label, s, "//"+bf.pkg)
		}
		t.Srcs = append(t.Srcs, f)
	}
	ds, err := stringList(deps)
	if err != nil {
		return nil, fmt.Errorf("%s: deps: %w", t.Label, err)
	}
	for _, d := range ds {
		r, err := resolve(d, bf.pkg)
		if err != nil {
			return nil, fmt.Errorf("%s: deps: %w", t.Label, err)
		}
		t.Deps = append(t.Deps, r)
	}
	if t.Inputs, err = stringList(inputs); err != nil {
		return nil, fmt.Errorf("%s: inputs: %w", t.Label, err)
	}
	if builder != "" {
		if t.Builder, err = fileOf(builder, ".nix"); err != nil || !l.g.files[t.Builder] {
			return nil, fmt.Errorf("%s: builder: no file %q", t.Label, builder)
		}
	}
	if attrs != nil {
		v, err := toJSON(attrs)
		if err != nil {
			return nil, fmt.Errorf("%s: attrs: %w", t.Label, err)
		}
		t.Attrs = v.(map[string]any)
	}
	if visibility == starlark.None {
		t.Visibility = []string{"//" + Product(bf.pkg) + "/..."}
	} else if v, ok := visibility.(*starlark.List); !ok {
		return nil, fmt.Errorf("%s: visibility: want a list", t.Label)
	} else if t.Visibility, err = stringList(v); err != nil {
		return nil, fmt.Errorf("%s: visibility: %w", t.Label, err)
	}
	for _, v := range t.Visibility {
		if v != "public" && !strings.HasPrefix(v, "//") {
			return nil, fmt.Errorf("%s: visibility: %q is neither public nor //<pkg>[/...]", t.Label, v)
		}
	}
	l.g.Targets[t.Label] = t
	return starlark.None, nil
}

// groups hold products one level down (nagaya ADR 0002), domains/ one level further down, by
// domain; under any other directory, the product is the top-level one.
var groups = map[string]int{"domains": 2, "libraries": 1, "tooling": 1}

// Product returns the directory of the package's product, as a label prefix
// (//domains/network/kekkai): the targets of a package are visible to those under it by default.
func Product(pkg string) string {
	parts := strings.Split(pkg, "/")
	if n, ok := groups[parts[0]]; ok && len(parts) > n && parts[n] != "" {
		return strings.Join(parts[:n+1], "/")
	}
	return parts[0]
}

func (l *loader) glob(th *starlark.Thread, b *starlark.Builtin, args starlark.Tuple, kwargs []starlark.Tuple) (starlark.Value, error) {
	bf, err := l.current(th, b)
	if err != nil {
		return nil, err
	}
	var include, exclude *starlark.List
	if err := starlark.UnpackArgs(b.Name(), args, kwargs, "include", &include, "exclude?", &exclude); err != nil {
		return nil, err
	}
	inc, err := stringList(include)
	if err != nil {
		return nil, err
	}
	exc, err := stringList(exclude)
	if err != nil {
		return nil, err
	}
	for _, p := range append(slices.Clone(inc), exc...) {
		if _, err := path.Match(p, ""); err != nil {
			return nil, fmt.Errorf("glob: bad pattern %q", p)
		}
	}
	var out []starlark.Value
	for _, f := range l.g.globIn(bf.pkg, inc, exc) {
		out = append(out, starlark.String(f))
	}
	return starlark.NewList(out), nil
}

// globIn lists the files of pkg (relative to it, sorted) matching an include pattern and no
// exclude pattern, without entering subpackages.
func (g *Graph) globIn(pkg string, include, exclude []string) []string {
	var out []string
	for f := range g.files {
		rel := f
		if pkg != "" {
			var ok bool
			if rel, ok = strings.CutPrefix(f, pkg+"/"); !ok {
				continue
			}
		}
		if g.nearestPkg(f) == pkg && matchAny(include, rel) && !matchAny(exclude, rel) {
			out = append(out, rel)
		}
	}
	slices.Sort(out)
	return out
}

// nearestPkg is the package owning file: its closest directory with a BUILD file, or "-" if none.
func (g *Graph) nearestPkg(file string) string {
	for d := pkgOf(file); ; d = pkgOf(d) {
		if g.pkgs[d] {
			return d
		}
		if d == "" {
			return "-"
		}
	}
}

func matchAny(patterns []string, name string) bool {
	for _, p := range patterns {
		if match(strings.Split(p, "/"), strings.Split(name, "/")) {
			return true
		}
	}
	return false
}

// match is path.Match per segment, where a "**" segment matches any number of segments.
func match(pattern, name []string) bool {
	if len(pattern) == 0 {
		return len(name) == 0
	}
	if pattern[0] == "**" {
		for i := range len(name) + 1 {
			if match(pattern[1:], name[i:]) {
				return true
			}
		}
		return false
	}
	if len(name) == 0 {
		return false
	}
	ok, _ := path.Match(pattern[0], name[0])
	return ok && match(pattern[1:], name[1:])
}

func stringList(l *starlark.List) ([]string, error) {
	if l == nil {
		return nil, nil
	}
	out := make([]string, 0, l.Len())
	for i := range l.Len() {
		s, ok := starlark.AsString(l.Index(i))
		if !ok {
			return nil, fmt.Errorf("want strings, got %s", l.Index(i).Type())
		}
		out = append(out, s)
	}
	return out, nil
}

// toJSON converts a Starlark value to what encoding/json marshals: strings, numbers, booleans,
// None, lists and dicts with string keys.
func toJSON(v starlark.Value) (any, error) {
	switch v := v.(type) {
	case starlark.NoneType:
		return nil, nil
	case starlark.Bool:
		return bool(v), nil
	case starlark.Int:
		i, ok := v.Int64()
		if !ok {
			return nil, fmt.Errorf("%s does not fit in 64 bits", v)
		}
		return i, nil
	case starlark.String:
		return string(v), nil
	case starlark.Indexable: // lists and tuples
		out := make([]any, v.Len())
		for i := range v.Len() {
			var err error
			if out[i], err = toJSON(v.Index(i)); err != nil {
				return nil, err
			}
		}
		return out, nil
	case *starlark.Dict:
		out := map[string]any{}
		for _, kv := range v.Items() {
			k, ok := kv[0].(starlark.String)
			if !ok {
				return nil, fmt.Errorf("dict key %s is not a string", kv[0])
			}
			var err error
			if out[string(k)], err = toJSON(kv[1]); err != nil {
				return nil, err
			}
		}
		return out, nil
	}
	return nil, fmt.Errorf("%s values cannot be passed to a builder", v.Type())
}
