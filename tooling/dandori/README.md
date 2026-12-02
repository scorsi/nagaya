# dandori (段取り)

The preparation and ordering of the work: nagaya's build graph and test runner. BUILD files in
Starlark declare targets next to the code; dandori computes what a change affects without
evaluating Nix, generates one derivation per target and lets Nix build and cache them.

Design: [docs/adr](docs/adr). Bootstrap (ADR 0008, step 2) in progress: BUILD files, the graph
and affected targets work; derivations and builds do not exist yet.

```sh
dandori affected [<base>]          # targets a change reaches (default base: merge base with main)
dandori query deps|rdeps <label>   # transitive dependencies or dependents
dandori query owner <file>         # targets listing the file in their srcs
dandori fmt [--check] [<file>...]  # format BUILD files (all of them by default)
```

## BUILD files

A target is `//<dir>:<name>`, `:<name>` in the same file, `//<dir>` when the name is the
directory's. Rules live in [rules/](rules) and end in the primitive:

```python
target(
    name = "x",
    kind = "go_library",       # rules for a lockfile's language share a prefix: go_, rust_, pnpm_
    srcs = glob(["*.go"], exclude = ["*_test.go"]),  # relative files; globs stop at subpackages
    deps = [":y", "//masu/proto"],
    visibility = None,         # default: the product, //<product>/...; or "public", "//<dir>", "//<dir>/..."
    inputs = ["nixpkgs"],      # root flake inputs used: a change of their lock affects the target
)
```

`affected` maps changed files to the targets listing them, their BUILD file's targets for a BUILD
file, the users of a `.star` file, the targets of the lockfile's language under its directory for
`Cargo.lock`, `go.mod`, `go.sum` and `pnpm-lock.yaml`, the targets using a changed input for
`flake.lock`; then adds the reverse dependencies. A deleted file reaches every target of its
package.

## Development

```sh
cd dandori && go test ./...    # in `nix develop .#dandori`, from the root
```

Its own BUILD files describe it: `dandori query deps //dandori`.
