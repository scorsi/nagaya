"""Files other targets read, such as protos or test vectors, at their repository paths."""

load("//dandori/rules:primitive.bzl", "target")

def files(name, srcs, visibility = None):
    target(
        name = name,
        kind = "files",
        srcs = srcs,
        visibility = visibility,
        builder = "//dandori/rules:files.nix",
    )
