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
        "oroshi-nix/Cargo.toml",
        "oroshi-server/Cargo.toml",
        "oroshi-store/Cargo.toml",
    ],
)
