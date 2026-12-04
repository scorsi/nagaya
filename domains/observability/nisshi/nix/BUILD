load("//dandori/rules:files.bzl", "files")
load("//dandori/rules:nix.bzl", "nix_fmt")

# The NixOS module, for the module evaluation and the system tests.
files(
    name = "module",
    srcs = ["module.nix"],
    # hikyaku's system tests run a real store (M2).
    visibility = [
        "//hikyaku/...",
        "//nisshi/...",
    ],
)

# The flake's package (crane), which no other target holds.
nix_fmt(
    name = "package",
    srcs = ["package.nix"],
)
