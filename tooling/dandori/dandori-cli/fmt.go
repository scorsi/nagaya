package main

import (
	"errors"
	"fmt"
	"io"
	"maps"
	"os"
	"os/exec"
	"path"
	"path/filepath"
	"slices"
	"strings"

	graph "github.com/scorsi/dandori/dandori-graph"
	nixgen "github.com/scorsi/dandori/dandori-nixgen"
)

// format formats BUILD files and the files of the fmt_lint targets (`<name>-fmt`) with their
// language's formatter, the rule's `fix` command (`check` with --check), its tools from the
// root flake.lock's nixpkgs: every such file, or the listed ones.
func format(root, here string, files, args []string, out io.Writer) error {
	check := len(args) > 0 && args[0] == "--check"
	if check {
		args = args[1:]
	}
	builds, others := buildFiles(files), []string(nil)
	if len(args) > 0 {
		builds = nil
		for _, a := range args {
			rel := path.Join(here, filepath.ToSlash(a))
			if filepath.IsAbs(a) {
				r, err := filepath.Rel(root, a)
				if err != nil {
					return err
				}
				rel = filepath.ToSlash(r)
			}
			if path.Base(rel) == "BUILD" {
				builds = append(builds, rel)
			} else {
				others = append(others, rel)
			}
		}
	}
	err := formatBuild(root, builds, check, out)
	if len(args) > 0 && len(others) == 0 {
		return err
	}
	return errors.Join(err, formatLanguages(root, files, others, check, out))
}

// fmtGroup is one formatter command and the files it runs on.
type fmtGroup struct {
	command string
	files   []string
}

// formatLanguages runs each fmt_lint target's formatter on its files, or only on the listed
// ones (repository-relative) when there are some.
func formatLanguages(root string, files, only []string, check bool, out io.Writer) error {
	g, err := graph.Load(root, files)
	if err != nil {
		return err
	}
	groups := map[string]*fmtGroup{}
	var tools []string
	for _, label := range slices.Sorted(maps.Keys(g.Targets)) {
		t := g.Targets[label]
		if t.Kind != "fmt_lint" {
			continue
		}
		command, _ := t.Attrs["fix"].(string)
		if check {
			command, _ = t.Attrs["check"].(string)
		}
		if command == "" {
			continue
		}
		var mine []string
		for _, f := range t.Srcs {
			if len(only) == 0 || slices.Contains(only, f) {
				mine = append(mine, f)
			}
		}
		if len(mine) == 0 {
			continue
		}
		if groups[command] == nil {
			groups[command] = &fmtGroup{command: command}
		}
		groups[command].files = append(groups[command].files, mine...)
		for _, tool := range t.Attrs["tools"].([]any) {
			tools = append(tools, tool.(string))
		}
	}
	if len(groups) == 0 {
		return nil
	}
	search := os.Getenv("PATH")
	if len(tools) > 0 {
		slices.Sort(tools)
		bin, err := buildTools(root, slices.Compact(tools))
		if err != nil {
			return err
		}
		search = bin + ":" + search
	}
	var failed int
	for _, command := range slices.Sorted(maps.Keys(groups)) {
		gr := groups[command]
		slices.Sort(gr.files)
		cmd := exec.Command("bash", append([]string{"-euo", "pipefail", "-c", command, "dandori-fmt"}, slices.Compact(gr.files)...)...)
		cmd.Dir = root
		cmd.Env = append(os.Environ(), "PATH="+search)
		cmd.Stdout, cmd.Stderr = out, out
		if err := cmd.Run(); err != nil {
			if !check {
				return fmt.Errorf("%s: %w", command, err)
			}
			failed++
		}
	}
	if failed > 0 {
		return fmt.Errorf("%d formatter(s) found unformatted files, run dandori fmt", failed)
	}
	return nil
}

// buildTools builds the nixpkgs packages tools and returns the bin directory joining them.
func buildTools(root string, tools []string) (string, error) {
	cmd := exec.Command("nix", "build", "--impure", "--no-link", "--print-out-paths", "--expr", nixgen.Tools(root, tools))
	var stderr strings.Builder
	cmd.Stderr = &stderr
	o, err := cmd.Output()
	if err != nil {
		return "", fmt.Errorf("building %s: %w: %s", strings.Join(tools, ", "), err, strings.TrimSpace(stderr.String()))
	}
	return strings.TrimSpace(string(o)) + "/bin", nil
}
