load("//tooling/dandori/rules:files.bzl", "files")
load("//tooling/dandori/rules:go.bzl", "go_module")
load("//tooling/dandori/rules:nix.bzl", "nix_fmt")

# The product's one version (ADR 0002): the binary built by dandori depends on it and prints it.
files(
    name = "version",
    srcs = ["VERSION"],
)

go_module(
    name = "mod",
    modules_hash = "sha256-4LppHlvDewiLvzHFx2LPdwCla1v+6EBDs/KaXgjZONU=",
)

# The flake module's files, which no other target holds: `flake-fmt` checks them (nixfmt).
nix_fmt(
    name = "flake",
    srcs = [
        "nix/example.nix",
        "nix/flake-module.nix",
        "nix/module.nix",
        "nix/package.nix",
        "nix/vm-test.nix",
        "nix/vm-test-edge.nix",
    ],
)
