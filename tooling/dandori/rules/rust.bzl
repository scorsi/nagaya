"""Rust rules (ADR 0004): one target per crate, built by crate2nix's buildRustCrate graph.

A crate's deps must match its Cargo.toml path dependencies (checked by dandori); third-party
crates come from Cargo.lock, never from BUILD files. Data a crate reads outside its directory
(protos, test vectors) comes from `files` targets in its deps.
"""

load("//tooling/dandori/rules:primitive.bzl", "target")

def rust_fmt(name, srcs, deps = [], visibility = None):
    """Makes `<name>-fmt`, rustfmt in check mode, when srcs hold .rs files.

    deps: the target's; its `files` deps reach the tree (a #[path] module) and are checked as
    well, with the repository's rustfmt.toml (//:lint-config).
    """
    checked = [s for s in srcs if s.endswith(".rs")]
    if not checked:
        return
    target(
        name = name + "-fmt",
        kind = "fmt_lint",
        srcs = checked,
        deps = deps + ["//:lint-config"],
        visibility = visibility,
        inputs = ["nixpkgs"],
        builder = "//tooling/dandori/rules:sh.nix",
        attrs = {
            # rustfmt's style edition is treefmt-nix's default, which the products' treefmt used.
            "command": "find . -name '*.rs' -print0 | xargs -0 rustfmt --check --edition 2024",
            # dandori fmt, on the listed files ("$@").
            "check": "rustfmt --check --edition 2024 \"$@\"",
            "fix": "rustfmt --edition 2024 \"$@\"",
            "tools": ["rustfmt"],
        },
    )

def _rust(kind, name, srcs, deps, visibility, tools, crate):
    """Also makes `<name>-fmt` (rustfmt) and `<name>-lint` (clippy)."""
    rust_fmt(name, srcs, deps, visibility)
    target(
        name = name,
        kind = kind,
        srcs = srcs,
        deps = deps,
        visibility = visibility,
        inputs = ["nixpkgs"],
        builder = "//tooling/dandori/rules:rust.nix",
        attrs = {"crate": crate, "tools": tools},
    )
    # clippy over the same crate, with --deny warnings (its tests too, as --all-targets); the
    # repository's clippy.toml applies.
    target(
        name = name + "-lint",
        kind = "rust_clippy_lint",
        srcs = srcs,
        deps = deps + ["//:lint-config"],
        visibility = visibility,
        inputs = ["nixpkgs"],
        builder = "//tooling/dandori/rules:rust.nix",
        attrs = {"crate": crate, "of": kind, "tools": tools},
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

def cargo_versions_test(name, deps, visibility = None):
    """One version per product (root ADR 0002): its crates' Cargo.toml and its VERSION file, if it
    has one, from `files` deps, all declare the same version (each binary prints its crate's).
    """
    target(
        name = name,
        kind = "cargo_versions_test",
        deps = deps,
        visibility = visibility,
        inputs = ["nixpkgs"],
        builder = "//tooling/dandori/rules:versions.nix",
    )
