// dandori is nagaya's build graph and test runner (docs/adr).
package main

import (
	"bytes"
	"errors"
	"fmt"
	"io"
	"os"
	"os/exec"
	"path"
	"path/filepath"
	"slices"
	"strings"

	"github.com/bazelbuild/buildtools/build"
	graph "github.com/scorsi/dandori/dandori-graph"
)

const usage = `usage: dandori affected [<base>]
       dandori query deps|rdeps <label>
       dandori query owner <file>
       dandori fmt [--check] [<file>...]
       dandori test [--all] [--timeout <d>] [--memory <size>] [//<dir>/... | <label>]...
       dandori gen [//<dir>/... | <label>]...`

func main() {
	cwd, err := os.Getwd()
	if err == nil {
		err = run(os.Args[1:], cwd, os.Stdout)
	}
	if err != nil {
		fmt.Fprintln(os.Stderr, "dandori:", err)
		os.Exit(1)
	}
}

func run(args []string, cwd string, out io.Writer) error {
	if len(args) == 0 {
		return errors.New(usage)
	}
	root, err := git(cwd, "rev-parse", "--show-toplevel")
	if err != nil {
		return err
	}
	root = strings.TrimSpace(root)
	// The working directory relative to the root: the package of relative labels and files.
	here, err := filepath.Rel(root, cwd)
	if err != nil {
		return err
	}
	here = strings.TrimPrefix(filepath.ToSlash(here), ".")
	files, err := listFiles(root)
	if err != nil {
		return err
	}
	switch cmd, rest := args[0], args[1:]; {
	case cmd == "fmt":
		return format(root, here, files, rest, out)
	case cmd == "test":
		return test(root, here, files, rest, out, false)
	case cmd == "gen":
		return test(root, here, files, rest, out, true)
	case cmd == "affected" && len(rest) <= 1:
		g, err := graph.Load(root, files)
		if err != nil {
			return err
		}
		labels, err := affected(root, g, rest)
		printLines(out, labels)
		return err
	case cmd == "query" && len(rest) == 2:
		g, err := graph.Load(root, files)
		if err != nil {
			return err
		}
		if rest[0] == "owner" {
			printLines(out, g.Owner(path.Join(here, filepath.ToSlash(rest[1]))))
			return nil
		}
		label, err := graph.Resolve(rest[1], here)
		if err != nil {
			return err
		}
		var labels []string
		switch rest[0] {
		case "deps":
			labels, err = g.Deps(label)
		case "rdeps":
			labels, err = g.Rdeps(label)
		default:
			return errors.New(usage)
		}
		printLines(out, labels)
		return err
	}
	return errors.New(usage)
}

func printLines(out io.Writer, lines []string) {
	for _, l := range lines {
		fmt.Fprintln(out, l)
	}
}

// affected lists the targets a change since base reaches; base defaults to the merge base
// with main.
func affected(root string, g *graph.Graph, args []string) ([]string, error) {
	var base string
	if len(args) == 1 {
		base = args[0]
	} else {
		mb, err := git(root, "merge-base", "main", "HEAD")
		if err != nil {
			return nil, err
		}
		base = strings.TrimSpace(mb)
	}
	diff, err := git(root, "diff", "-z", "--name-only", "--no-renames", base, "--")
	if err != nil {
		return nil, err
	}
	untracked, err := git(root, "ls-files", "-z", "--others", "--exclude-standard")
	if err != nil {
		return nil, err
	}
	changed := split0(diff + untracked)
	var inputs []string
	if slices.Contains(changed, "flake.lock") {
		// Absent at the base: every input counts as changed.
		old, _ := git(root, "show", base+":flake.lock")
		cur, err := os.ReadFile(filepath.Join(root, "flake.lock"))
		if err != nil && !errors.Is(err, os.ErrNotExist) {
			return nil, err
		}
		if inputs, err = graph.ChangedInputs([]byte(old), cur); err != nil {
			return nil, fmt.Errorf("flake.lock: %w", err)
		}
	}
	return g.Affected(changed, inputs), nil
}

// listFiles lists the files of the working tree that git tracks or would track.
func listFiles(root string) ([]string, error) {
	ls, err := git(root, "ls-files", "-z", "--cached", "--others", "--exclude-standard")
	if err != nil {
		return nil, err
	}
	var files []string
	for _, f := range split0(ls) {
		// Tracked but deleted in the working tree.
		if _, err := os.Lstat(filepath.Join(root, f)); err == nil {
			files = append(files, f)
		}
	}
	slices.Sort(files)
	return slices.Compact(files), nil
}

// formatBuild rewrites BUILD files (repository-relative) in the canonical style, or with check
// lists those that are not.
func formatBuild(root string, builds []string, check bool, out io.Writer) error {
	var unformatted int
	for _, rel := range builds {
		f := filepath.Join(root, rel)
		data, err := os.ReadFile(f)
		if err != nil {
			return err
		}
		parsed, err := build.ParseBuild(f, data)
		if err != nil {
			return err
		}
		formatted := build.Format(parsed)
		if bytes.Equal(data, formatted) {
			continue
		}
		if check {
			fmt.Fprintln(out, rel)
			unformatted++
		} else if err := os.WriteFile(f, formatted, 0o644); err != nil {
			return err
		}
	}
	if unformatted > 0 {
		return fmt.Errorf("%d BUILD file(s) not formatted, run dandori fmt", unformatted)
	}
	return nil
}

// buildFiles lists the BUILD files among files.
func buildFiles(files []string) []string {
	var builds []string
	for _, f := range files {
		if path.Base(f) == "BUILD" {
			builds = append(builds, f)
		}
	}
	return builds
}

func git(dir string, args ...string) (string, error) {
	cmd := exec.Command("git", append([]string{"-C", dir}, args...)...)
	var stderr bytes.Buffer
	cmd.Stderr = &stderr
	o, err := cmd.Output()
	if err != nil {
		return "", fmt.Errorf("git %s: %w: %s", strings.Join(args, " "), err, strings.TrimSpace(stderr.String()))
	}
	return string(o), nil
}

func split0(s string) []string {
	return strings.FieldsFunc(s, func(r rune) bool { return r == 0 })
}
