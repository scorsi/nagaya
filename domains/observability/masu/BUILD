load("//tooling/dandori/rules:files.bzl", "files")
load("//tooling/dandori/rules:nix.bzl", "nix_fmt")

# The flake module's files, which no other target holds: `flake-fmt` checks them (nixfmt).
nix_fmt(
    name = "flake",
    srcs = [
        "nix/flake-module.nix",
        "nix/package.nix",
    ],
)

# The crates' manifests, for tests/versions.
files(
    name = "manifests",
    srcs = [
        "VERSION",
        "masu-cli/Cargo.toml",
        "masu-core/Cargo.toml",
        "masu-query/Cargo.toml",
        "masu-store/Cargo.toml",
        "masu-testkit/Cargo.toml",
    ],
)
