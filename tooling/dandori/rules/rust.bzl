"""Rust rules (ADR 0004): one target per crate, built by crate2nix's buildRustCrate graph.

A crate's deps must match its Cargo.toml path dependencies (checked by dandori); third-party
crates come from Cargo.lock, never from BUILD files. Data a crate reads outside its directory
(protos, test vectors) comes from `files` targets in its deps.
"""

load("//dandori/rules:primitive.bzl", "target")
load("//dandori/rules:sh.bzl", "sh_test")

# rustfmt's style edition: treefmt-nix's default, which the products' treefmt used.
_FMT_EDITION = "2024"

def _rust(kind, name, srcs, deps, visibility, tools, crate):
    """Also makes `<name>-fmt`, rustfmt --check over the target's Rust files."""
    rs = [s for s in srcs if s.endswith(".rs")]
    if rs:
        sh_test(
            name = name + "-fmt",
            srcs = rs,
            # Only `files` deps reach the tree: a #[path] module outside the crate resolves.
            deps = deps,
            command = "find . -name '*.rs' -print0 | xargs -0 rustfmt --check --edition " + _FMT_EDITION,
            tools = ["rustfmt"],
            visibility = visibility,
        )
    target(
        name = name,
        kind = kind,
        srcs = srcs,
        deps = deps,
        visibility = visibility,
        inputs = ["nixpkgs"],
        builder = "//dandori/rules:rust.nix",
        attrs = {"crate": crate, "tools": tools},
    )

def rust_library(name, srcs, deps = [], tools = [], crate = None, visibility = None):
    """A crate's library. crate: its Cargo package name, the directory's by default.

    tools: nixpkgs packages its build script runs, such as protobuf.
    """
    _rust("rust_library", name, srcs, deps, visibility, tools, crate)

def rust_binary(name, srcs, deps = [], tools = [], crate = None, visibility = None):
    """A crate with binaries (and possibly a library), built once."""
    _rust("rust_binary", name, srcs, deps, visibility, tools, crate)

def rust_test(name, srcs, deps = [], tools = [], crate = None, visibility = None):
    """A crate's tests: its unit tests and tests/, with its dev-dependencies.

    srcs: what only the tests read (tests/, testdata); deps: the crate's own target, plus
    the crates and files its tests use. tools: nixpkgs packages present when they run.
    """
    _rust("rust_test", name, srcs, deps, visibility, tools, crate)
