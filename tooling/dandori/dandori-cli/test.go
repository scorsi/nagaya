package main

import (
	"bufio"
	"bytes"
	"context"
	"encoding/json"
	"errors"
	"flag"
	"fmt"
	"io"
	"maps"
	"os"
	"os/exec"
	"path/filepath"
	"slices"
	"strings"
	"time"

	graph "github.com/scorsi/dandori/dandori-graph"
	nixgen "github.com/scorsi/dandori/dandori-nixgen"
	rust "github.com/scorsi/dandori/dandori-rust"
)

// test builds test and lint targets (ADR 0005, 0006): the affected ones, those under patterns
// (//<dir>/... or labels), or --all. A test target's output is the proof it passed. Generated
// code (`_gen` targets) is built with them and linked into the working tree; with gen, only it,
// every such target by default (dandori gen).
func test(root, here string, files, args []string, out io.Writer, gen bool) error {
	fs := flag.NewFlagSet("test", flag.ContinueOnError)
	fs.SetOutput(out)
	all := fs.Bool("all", false, "every test target")
	timeout := fs.Duration("timeout", 30*time.Minute, "per target build timeout")
	memory := fs.String("memory", "8G", "memory cap of each build (systemd MemoryMax)")
	if err := fs.Parse(args); err != nil {
		return err
	}
	// An unformatted BUILD file fails the run (ADR 0003).
	if err := formatBuild(root, buildFiles(files), true, out); err != nil {
		return err
	}
	g, err := graph.Load(root, files)
	if err != nil {
		return err
	}
	var labels []string
	switch {
	case *all || gen && fs.NArg() == 0:
		labels = slices.Collect(maps.Keys(g.Targets))
	case fs.NArg() > 0:
		if labels, err = match(g, here, fs.Args()); err != nil {
			return err
		}
	default:
		if labels, err = affected(root, g, nil); err != nil {
			return err
		}
	}
	labels = slices.DeleteFunc(labels, func(l string) bool {
		k := g.Targets[l].Kind
		return !checked(k) || gen && !generated(k)
	})
	slices.Sort(labels)
	if len(labels) == 0 {
		fmt.Fprintln(out, "no test target to run")
		return nil
	}
	workspaces, err := rust.Prepare(root, g)
	if err != nil {
		return err
	}
	file, err := nixgen.Write(root, g, workspaces)
	if err != nil {
		return err
	}
	if err := pruneRoots(root, g); err != nil {
		return err
	}
	jobs, err := evaluate(nixgen.Expr(file, labels))
	if err != nil {
		return err
	}
	var failed int
	for _, l := range labels {
		status, log := "failed", ""
		switch j, ok := jobs[l]; {
		case !ok:
			log = "not evaluated"
		case j.Error != "":
			log = j.Error
		case generated(g.Targets[l].Kind):
			// Always realised: its GC root keeps the linked code, substituted if need be.
			if status, log = realise(root, l, j.DrvPath, *timeout, *memory); status == "built" {
				if j.cached() {
					status = "cached"
				}
				if err := link(root, g.Targets[l]); err != nil {
					status, log = "failed", err.Error()
				}
			}
		case j.cached():
			status = "cached"
		default:
			status, log = realise(root, l, j.DrvPath, *timeout, *memory)
		}
		fmt.Fprintf(out, "%-8s %s\n", status, l)
		if log != "" {
			fmt.Fprintln(out, indent(log))
		}
		if status != "cached" && status != "built" {
			failed++
		}
	}
	if failed > 0 {
		return fmt.Errorf("%d of %d test targets failed", failed, len(labels))
	}
	return nil
}

// checked tells the kinds `dandori test` builds: tests and lints, whose output is the proof
// they passed, and generated code, linked into the working tree.
func checked(kind string) bool {
	return strings.HasSuffix(kind, "_test") || strings.HasSuffix(kind, "_lint") || generated(kind)
}

// generated tells the kinds of generated code (rules/proto.bzl): their output is laid out as
// the repository at <pkg>/dandori-out/<name>.
func generated(kind string) bool {
	return strings.HasSuffix(kind, "_gen")
}

// link points <pkg>/dandori-out/<name> in the working tree at t's built code, under its GC
// root; the directory ignores itself, as the root's dandori-out does.
func link(root string, t *graph.Target) error {
	name := t.Label[strings.LastIndex(t.Label, ":")+1:]
	out, err := filepath.EvalSymlinks(filepath.Join(root, nixgen.Dir, "roots", rootName(t.Label)))
	if err != nil {
		return err
	}
	dir := filepath.Join(root, t.Pkg, nixgen.Dir)
	if err := os.MkdirAll(dir, 0o755); err != nil {
		return err
	}
	if err := os.WriteFile(filepath.Join(dir, ".gitignore"), []byte("*\n"), 0o644); err != nil {
		return err
	}
	dst := filepath.Join(dir, name)
	if err := os.RemoveAll(dst); err != nil {
		return err
	}
	return os.Symlink(filepath.Join(out, t.Pkg, nixgen.Dir, name), dst)
}

// match expands //<dir>/... and labels, possibly relative to here, into targets.
func match(g *graph.Graph, here string, patterns []string) ([]string, error) {
	var out []string
	for _, p := range patterns {
		if dir, ok := strings.CutSuffix(p, "/..."); ok {
			dir = strings.TrimPrefix(dir, "//")
			n := len(out)
			for l, t := range g.Targets {
				if dir == "" || t.Pkg == dir || strings.HasPrefix(t.Pkg, dir+"/") {
					out = append(out, l)
				}
			}
			if len(out) == n {
				return nil, fmt.Errorf("no target under %s", p)
			}
			continue
		}
		l, err := graph.Resolve(p, here)
		if err != nil {
			return nil, err
		}
		if g.Targets[l] == nil {
			return nil, fmt.Errorf("no target %s", l)
		}
		out = append(out, l)
	}
	return out, nil
}

// job is one line of nix-eval-jobs.
type job struct {
	Attr        string `json:"attr"`
	DrvPath     string `json:"drvPath"`
	Error       string `json:"error"`
	CacheStatus string `json:"cacheStatus"`
}

// cached: built here or in a substituter, so not even substituted (ADR 0006).
func (j job) cached() bool {
	return j.CacheStatus == "local" || j.CacheStatus == "cached"
}

// evaluate runs nix-eval-jobs on expr: parallel workers with a memory cap each.
func evaluate(expr string) (map[string]job, error) {
	cmd := exec.Command("nix-eval-jobs", "--impure", "--check-cache-status", "--workers", "2",
		"--max-memory-size", "2048", "--expr", expr)
	var stderr bytes.Buffer
	cmd.Stderr = &stderr
	o, err := cmd.Output()
	if err != nil {
		return nil, fmt.Errorf("nix-eval-jobs: %w\n%s", err, tail(stderr.String(), 20))
	}
	jobs := map[string]job{}
	sc := bufio.NewScanner(bytes.NewReader(o))
	sc.Buffer(nil, 64<<20)
	for sc.Scan() {
		var j job
		if err := json.Unmarshal(sc.Bytes(), &j); err != nil {
			return nil, fmt.Errorf("nix-eval-jobs: %w: %s", err, sc.Text())
		}
		jobs[j.Attr] = j
	}
	return jobs, sc.Err()
}

// scoped runs builds in a memory-capped systemd scope where systemd is there.
var scoped = func() bool {
	_, err := exec.LookPath("systemd-run")
	return err == nil
}

// realise builds drv under a GC root in dandori-out/roots, killed past timeout. It returns the
// status and, on failure, the log's last lines.
func realise(root, label, drv string, timeout time.Duration, memory string) (string, string) {
	gcroot := filepath.Join(root, nixgen.Dir, "roots", rootName(label))
	argv := []string{"nix", "build", "--print-build-logs", "-o", gcroot, drv + "^*"}
	if scoped() {
		argv = append([]string{"systemd-run", "--user", "--scope", "--quiet", "-p", "MemoryMax=" + memory, "-p", "MemorySwapMax=2G"}, argv...)
	}
	ctx, cancel := context.WithTimeout(context.Background(), timeout)
	defer cancel()
	cmd := exec.CommandContext(ctx, argv[0], argv[1:]...)
	var log bytes.Buffer
	cmd.Stdout, cmd.Stderr = &log, &log
	cmd.WaitDelay = 5 * time.Second // a child holding the log open must not outlive the kill
	err := cmd.Run()
	switch {
	case ctx.Err() != nil:
		return "timeout", fmt.Sprintf("killed after %s\n%s", timeout, tail(log.String(), 20))
	case err != nil:
		return "failed", tail(log.String(), 20)
	}
	return "built", ""
}

func tail(s string, n int) string {
	lines := strings.Split(strings.TrimRight(s, "\n"), "\n")
	return strings.Join(lines[max(0, len(lines)-n):], "\n")
}

func indent(s string) string {
	return "    " + strings.ReplaceAll(s, "\n", "\n    ")
}

func rootName(label string) string {
	return strings.NewReplacer("//", "", "/", "-", ":", "-").Replace(label)
}

// pruneRoots removes the GC roots of targets that no longer exist, so that their outputs can be
// collected.
func pruneRoots(root string, g *graph.Graph) error {
	dir := filepath.Join(root, nixgen.Dir, "roots")
	entries, err := os.ReadDir(dir)
	if errors.Is(err, os.ErrNotExist) {
		return nil
	} else if err != nil {
		return err
	}
	keep := map[string]bool{}
	for l := range g.Targets {
		keep[rootName(l)] = true
	}
	for _, e := range entries {
		if !keep[e.Name()] && e.Type()&os.ModeSymlink != 0 {
			if err := os.Remove(filepath.Join(dir, e.Name())); err != nil {
				return err
			}
		}
	}
	return nil
}
