load("//tooling/dandori/rules:files.bzl", "files")
load("//tooling/dandori/rules:nix.bzl", "nix_fmt")

# The flake module's files, which no other target holds: `flake-fmt` checks them (nixfmt).
nix_fmt(
    name = "flake",
    srcs = [
        "nix/flake-module.nix",
        "nix/modules.nix",
        "nix/package.nix",
        "nix/perSystem.nix",
    ],
)

# The crates' manifests, for tests/versions.
files(
    name = "manifests",
    srcs = [
        "VERSION",
        "hikyaku-agent/Cargo.toml",
        "hikyaku-testkit/Cargo.toml",
    ],
)
