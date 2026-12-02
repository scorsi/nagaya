package graph

import (
	"errors"
	"fmt"
	"maps"
	"slices"
	"strings"
)

// check refuses unknown dependencies, visibility violations and cycles, and indexes the graph.
func (g *Graph) check() error {
	var errs []error
	for _, label := range slices.Sorted(maps.Keys(g.Targets)) {
		t := g.Targets[label]
		for _, s := range t.Srcs {
			g.owners[s] = append(g.owners[s], label)
		}
		for _, d := range t.Deps {
			dep, ok := g.Targets[d]
			switch {
			case !ok:
				errs = append(errs, fmt.Errorf("%s: unknown dependency %s", label, d))
			case !dep.visibleFrom(t.Pkg):
				errs = append(errs, fmt.Errorf("%s: %s is not visible from //%s", label, d, t.Pkg))
			default:
				g.rdeps[d] = append(g.rdeps[d], label)
			}
		}
	}
	if len(errs) > 0 {
		return errors.Join(errs...)
	}
	return g.cycles()
}

func (t *Target) visibleFrom(pkg string) bool {
	if pkg == t.Pkg {
		return true
	}
	for _, v := range t.Visibility {
		if v == "public" {
			return true
		}
		if p, ok := strings.CutSuffix(v[2:], "/..."); ok {
			if p == "" || pkg == p || strings.HasPrefix(pkg, p+"/") {
				return true
			}
		} else if v[2:] == pkg {
			return true
		}
	}
	return false
}

func (g *Graph) cycles() error {
	const (
		visiting = 1
		done     = 2
	)
	state := map[string]int{}
	var stack []string
	var errs []error
	var visit func(string)
	visit = func(label string) {
		switch state[label] {
		case visiting:
			i := slices.Index(stack, label)
			errs = append(errs, fmt.Errorf("dependency cycle: %s", strings.Join(append(stack[i:], label), " -> ")))
			return
		case done:
			return
		}
		state[label] = visiting
		stack = append(stack, label)
		for _, d := range g.Targets[label].Deps {
			visit(d)
		}
		stack = stack[:len(stack)-1]
		state[label] = done
	}
	for _, label := range slices.Sorted(maps.Keys(g.Targets)) {
		visit(label)
	}
	return errors.Join(errs...)
}

// Deps lists the transitive dependencies of label, sorted.
func (g *Graph) Deps(label string) ([]string, error) {
	return g.closure(label, func(l string) []string { return g.Targets[l].Deps })
}

// Rdeps lists the targets depending on label, transitively, sorted.
func (g *Graph) Rdeps(label string) ([]string, error) {
	return g.closure(label, func(l string) []string { return g.rdeps[l] })
}

func (g *Graph) closure(label string, next func(string) []string) ([]string, error) {
	if g.Targets[label] == nil {
		return nil, fmt.Errorf("no target %s", label)
	}
	seen := reach([]string{label}, next)
	delete(seen, label)
	return slices.Sorted(maps.Keys(seen)), nil
}

func reach(from []string, next func(string) []string) map[string]bool {
	seen := map[string]bool{}
	for len(from) > 0 {
		l := from[len(from)-1]
		from = from[:len(from)-1]
		if !seen[l] {
			seen[l] = true
			from = append(from, next(l)...)
		}
	}
	return seen
}

// Owner lists the targets whose srcs contain file (repository-relative).
func (g *Graph) Owner(file string) []string {
	return g.owners[file]
}

// Resolve turns a label, possibly relative to pkg, into a full one.
func Resolve(label, pkg string) (string, error) {
	return resolve(label, pkg)
}
