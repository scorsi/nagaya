"""Files other targets read, such as protos or test vectors, at their repository paths."""

load("//dandori/rules:check.bzl", "fmt_check")
load("//dandori/rules:go.bzl", "GO_FORMATTER")
load("//dandori/rules:nix.bzl", "NIX_FORMATTER")
load("//dandori/rules:primitive.bzl", "target")
load("//dandori/rules:rust.bzl", "RUST_FORMATTER")

def files(name, srcs, visibility = None):
    fmt_check(name, srcs, [], [GO_FORMATTER, NIX_FORMATTER, RUST_FORMATTER], visibility)
    target(
        name = name,
        kind = "files",
        srcs = srcs,
        visibility = visibility,
        builder = "//dandori/rules:files.nix",
    )
