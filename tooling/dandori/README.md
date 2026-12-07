# dandori (段取り)

The preparation and ordering of the work: nagaya's build graph and test runner. BUILD files in
Starlark declare targets next to the code; dandori computes what a change affects without
evaluating Nix, generates one derivation per target and lets Nix build and cache them.

Design: [docs/adr](docs/adr). Bootstrap (ADR 0008, step 2): BUILD files, the graph, affected
targets, one generated derivation per target and their builds; Go rules only.

```sh
dandori affected [<base>]          # targets a change reaches (default base: merge base with main)
dandori query deps|rdeps <label>   # transitive dependencies or dependents
dandori query owner <file>         # targets listing the file in their srcs
dandori fmt [--check] [<file>...]  # format BUILD files and every -fmt target's files (all by default)
dandori test [--all] [//<dir>/... | <label>]...  # build test targets: the affected ones by default
dandori gen [//<dir>/... | <label>]...             # build generated code and link it into the tree
```

## BUILD files

A target is `//<dir>:<name>`, `:<name>` in the same file, `//<dir>` when the name is the
directory's. Rules live in [rules/](rules) and end in the primitive, declared for editors
in [rules/primitive.bzl](rules/primitive.bzl) (ADR 0010; the root `WORKSPACE` is only for starpls).
A product is the directory under `domains/<domain>/`, `libraries/` and `tooling/`, the top-level
directory anywhere else: it is what a target is visible to by default.

```python
target(
    name = "x",
    kind = "go_library",       # rules for a lockfile's language share a prefix: go_, rust_, pnpm_
    srcs = glob(["*.go"], exclude = ["*_test.go"]),  # relative files; globs stop at subpackages
    deps = [":y", "//domains/observability/masu/proto"],
    visibility = None,         # default: the product, //<product>/...; or "public", "//<dir>", "//<dir>/..."
    inputs = ["nixpkgs"],      # root flake inputs used: a change of their lock affects the target
    builder = "//tooling/dandori/rules:go.nix",  # turns the target into a derivation
    attrs = {"tools": ["git"]},          # JSON-like values for the builder
)
```

`affected` maps changed files to the targets listing them, their BUILD file's targets for a BUILD
file, the users of a `.bzl` file, the targets of the lockfile's language under its directory for
`Cargo.lock`, `go.mod`, `go.sum` and `pnpm-lock.yaml`, the targets using a changed input for
`flake.lock`; then adds the reverse dependencies. A deleted file reaches every target of its
package.

## Builds

`dandori test` checks the BUILD files are formatted, writes `dandori-out/default.nix` (one
derivation per target: its declared files through `lib.fileset`, its dependencies' outputs, the
inputs of the root `flake.lock` through `fetchTree`), evaluates the selected test targets with
`nix-eval-jobs`, skips those already built or substitutable, and builds the others one by one
under a GC root in `dandori-out/roots/`, in a memory-capped systemd scope (`--memory`, 8G) with a
timeout (`--timeout`, 30m). It reports each target as cached, built, failed or timeout.

Go: a `go_module` per `go.mod` (`modules_hash` is the hash of its third-party modules: set it to
`""` and read the value from the first build), on which every Go target of the module depends.

Go: a `go_binary` may give its binary another name than its target's (`bin`):
`genkan-server` builds `genkan`, and the tests find the package under the binary's name.

Rust: a `rust_library`, `rust_binary` or `rust_test` per crate, its `deps` matching its
`Cargo.toml` path dependencies (checked before each run). For each Cargo workspace, dandori
generates `dandori-out/cargo/<ws>/Cargo.nix` with crate2nix when a `Cargo.toml` or the
`Cargo.lock` changes: one `buildRustCrate` derivation per crate, features resolved per root
crate as cargo does. A crate is built from its declared files only; what it reads outside its
directory (protos, test vectors, a `#[path]` module) comes from `files` targets in its deps.
crate2nix does not enable the features an optional dependency's own feature turns on (ed25519-dalek's
`zeroize` through `zeroize/alloc`, without `curve25519-dalek/zeroize`): name such a feature in
`Cargo.toml`, as kekkai-core and oroshi-nix do for ed25519-dalek's `zeroize`.

Protobuf: a `proto_library` is its descriptor set (protoc run once) and a `<name>-rust` target,
the code of nixpkgs' `protoc-gen-prost` and `protoc-gen-tonic`, laid out at
`<dir>/dandori-out/<name>/`: a crate depending on it finds it there in its build, and
`dandori test` and `dandori gen` link it there in the working tree (ignored by git) for cargo.

Nix: a `nix_test` is a file `{ pkgs, lib }: <derivation>` of assertions (module evaluations,
the crate graph of its Rust deps), its `pkgs` holding the deps' crates under their names.

## Development

```sh
cd dandori && go test ./...    # in `nix develop .#dandori`, from the root
```

Code: `dandori-cli` (the `dandori` binary), `dandori-graph` (BUILD files, graph, affected
targets), `dandori-nixgen` (generated Nix), `dandori-rust` (Cargo workspaces), `rules/`
(Starlark rules and their Nix builders).
Its own BUILD files describe it: `dandori query deps //tooling/dandori/dandori-cli:dandori`.
