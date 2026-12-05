"""Nix: no build rule of its own (NixOS modules are `files`, machines are system tests'); the
check its files are formatted with, and tests that are Nix expressions of assertions."""

load("//tooling/dandori/rules:primitive.bzl", "target")

def nix_fmt(name, srcs, deps = [], visibility = None):
    """Makes `<name>-fmt`, nixfmt in check mode, when srcs hold .nix files.

    deps: the target's; its `files` deps reach the tree (an imported NixOS module) and are
    checked as well.
    """
    checked = [s for s in srcs if s.endswith(".nix")]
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
            "command": "find . -name '*.nix' -print0 | xargs -0 nixfmt --check",
            # dandori fmt, on the listed files ("$@").
            "check": "nixfmt --check \"$@\"",
            "fix": "nixfmt \"$@\"",
            "tools": ["nixfmt"],
        },
    )

def nix_test(name, srcs, expr, deps = [], visibility = None):
    """A Nix expression of assertions: the file expr, a function `{ pkgs, lib }: <derivation>`,
    whose evaluation fails on a broken assertion and whose derivation may run checks of its own.

    srcs holds expr and what it reads, laid out as in the repository with the files of its
    `files` deps (a product's NixOS modules). Its pkgs has the deps' Rust crates under their
    crate names, as a system test's machines (system_test.bzl): their binaries, and their crate
    graph (`completeDeps`, `crateFeatures`). Also makes `<name>-fmt`.
    """
    nix_fmt(name, srcs, deps, visibility)
    target(
        name = name,
        kind = "nix_test",
        srcs = srcs,
        deps = deps,
        visibility = visibility,
        inputs = ["nixpkgs"],
        builder = "//tooling/dandori/rules:nix.nix",
        attrs = {"expr": expr},
    )
