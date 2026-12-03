package main

import (
	"errors"
	"os"
	"path/filepath"
	"strings"
	"testing"

	graph "github.com/scorsi/dandori/dandori-graph"
)

// fakeNix puts nix-eval-jobs and nix scripts first in PATH: the evaluation reports one target
// of each status, nix fails or hangs on the derivations named so, and logs its arguments.
func fakeNix(t *testing.T) string {
	t.Helper()
	bin := t.TempDir()
	scripts := map[string]string{
		"nix-eval-jobs": `cat <<'EOF'
{"attr":"//p:ok_test","drvPath":"/nix/store/ok.drv","cacheStatus":"notBuilt"}
{"attr":"//p:cached_test","drvPath":"/nix/store/cached.drv","cacheStatus":"cached"}
{"attr":"//p:bad_test","error":"error: boom"}
{"attr":"//p:fail_test","drvPath":"/nix/store/fail.drv","cacheStatus":"notBuilt"}
{"attr":"//p:slow_test","drvPath":"/nix/store/slow.drv","cacheStatus":"notBuilt"}
{"attr":"//p:style","drvPath":"/nix/store/style.drv","cacheStatus":"notBuilt"}
EOF`,
		"nix": `echo "$@" >> "$(dirname "$0")/nix.log"
case "$*" in
  *fail.drv*) echo "building fail"; echo "error: tests failed"; exit 1 ;;
  *slow.drv*) exec sleep 30 ;;
esac`,
	}
	for name, body := range scripts {
		if err := os.WriteFile(filepath.Join(bin, name), []byte("#!/bin/sh\n"+body+"\n"), 0o755); err != nil {
			t.Fatal(err)
		}
	}
	t.Setenv("PATH", bin+string(os.PathListSeparator)+os.Getenv("PATH"))
	old := scoped
	scoped = func() bool { return false }
	t.Cleanup(func() { scoped = old })
	return filepath.Join(bin, "nix.log")
}

func testRepo(t *testing.T) string {
	files := sample()
	var build strings.Builder
	for _, name := range []string{"ok", "cached", "bad", "fail", "slow"} {
		build.WriteString("target(\n    name = \"" + name + "_test\",\n    kind = \"go_test\",\n)\n\n")
	}
	build.WriteString("target(\n    name = \"style\",\n    kind = \"lua_lint\",\n)\n\n")
	files["p/BUILD"] += "\n" + strings.TrimSuffix(build.String(), "\n")
	return gitRepo(t, files)
}

func TestTest(t *testing.T) {
	log := fakeNix(t)
	root := testRepo(t)
	// A root of a target that no longer exists goes; a file that is not a root stays.
	roots := filepath.Join(root, "dandori-out", "roots")
	if err := os.MkdirAll(roots, 0o755); err != nil {
		t.Fatal(err)
	}
	if err := os.Symlink("/nix/store/gone", filepath.Join(roots, "p-gone_test")); err != nil {
		t.Fatal(err)
	}
	write(t, roots, map[string]string{"notes": ""})
	out, err := dandori(t, root, "test", "--timeout", "1s", "//p/...")
	if err == nil || err.Error() != "3 of 6 test targets failed" {
		t.Fatalf("err = %v", err)
	}
	for _, want := range []string{
		"failed   //p:bad_test\n    error: boom\n",
		"cached   //p:cached_test\n",
		"failed   //p:fail_test\n    building fail\n    error: tests failed\n",
		"built    //p:ok_test\n",
		"timeout  //p:slow_test\n    killed after 1s\n",
		"built    //p:style\n", // lints run too
	} {
		if !strings.Contains(out, want) {
			t.Errorf("report lacks %q:\n%s", want, out)
		}
	}
	calls, _ := os.ReadFile(log)
	root, _ = filepath.EvalSymlinks(root)
	if !strings.Contains(string(calls), "build --print-build-logs -o "+root+"/dandori-out/roots/p-ok_test /nix/store/ok.drv^*") {
		t.Errorf("nix calls:\n%s", calls)
	}
	if strings.Contains(string(calls), "cached.drv") {
		t.Error("a cached target was built")
	}
	if _, err := os.Stat(filepath.Join(root, "dandori-out/default.nix")); err != nil {
		t.Error(err)
	}
	if _, err := os.Lstat(filepath.Join(roots, "p-gone_test")); !errors.Is(err, os.ErrNotExist) {
		t.Errorf("stale root kept: %v", err)
	}
	if _, err := os.Stat(filepath.Join(roots, "notes")); err != nil {
		t.Error(err)
	}
}

func TestTestSelection(t *testing.T) {
	fakeNix(t)
	root := testRepo(t)
	// Only test targets, and only those asked for.
	out, err := dandori(t, root, "test", "//p:ok_test", "//p:a")
	if err != nil || out != "built    //p:ok_test\n" {
		t.Fatalf("test //p:ok_test //p:a = %q, %v", out, err)
	}
	if out, err := dandori(t, root, "test"); err != nil || out != "no test target to run\n" {
		t.Fatalf("test without change = %q, %v", out, err)
	}
	if _, err := dandori(t, root, "test", "//nope/..."); err == nil {
		t.Fatal("an empty pattern was accepted")
	}
	write(t, root, map[string]string{"p/BUILD": `target(name="x_test",kind="go_test")`})
	if out, err := dandori(t, root, "test", "--all"); err == nil || out != "p/BUILD\n" {
		t.Fatalf("test with an unformatted BUILD file = %q, %v", out, err)
	}
}

func TestLink(t *testing.T) {
	root, store := t.TempDir(), t.TempDir()
	// A built _gen output, laid out as the repository, behind its GC root.
	code := filepath.Join(store, "p", "dandori-out", "g")
	if err := os.MkdirAll(code, 0o755); err != nil {
		t.Fatal(err)
	}
	write(t, code, map[string]string{"x.rs": "// x"})
	roots := filepath.Join(root, "dandori-out", "roots")
	if err := os.MkdirAll(roots, 0o755); err != nil {
		t.Fatal(err)
	}
	if err := os.Symlink(store, filepath.Join(roots, "p-g")); err != nil {
		t.Fatal(err)
	}
	target := &graph.Target{Label: "//p:g", Pkg: "p"}
	for range 2 { // relinking replaces the link
		if err := link(root, target); err != nil {
			t.Fatal(err)
		}
	}
	if b, err := os.ReadFile(filepath.Join(root, "p/dandori-out/g/x.rs")); err != nil || string(b) != "// x" {
		t.Fatalf("linked code: %q, %v", b, err)
	}
	if b, _ := os.ReadFile(filepath.Join(root, "p/dandori-out/.gitignore")); string(b) != "*\n" {
		t.Fatalf(".gitignore: %q", b)
	}
}
