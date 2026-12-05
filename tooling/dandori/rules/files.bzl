"""Files other targets read, such as protos or test vectors, at their repository paths."""

load("//tooling/dandori/rules:go.bzl", "go_fmt")
load("//tooling/dandori/rules:nix.bzl", "nix_fmt")
load("//tooling/dandori/rules:primitive.bzl", "target")
load("//tooling/dandori/rules:rust.bzl", "rust_fmt")

def files(name, srcs, visibility = None):
    """Also makes `<name>-fmt` for the language of its srcs: one formatted language per target
    (two would declare `<name>-fmt` twice)."""
    go_fmt(name, srcs, visibility = visibility)
    nix_fmt(name, srcs, visibility = visibility)
    rust_fmt(name, srcs, visibility = visibility)
    target(
        name = name,
        kind = "files",
        srcs = srcs,
        visibility = visibility,
        builder = "//tooling/dandori/rules:files.nix",
    )
