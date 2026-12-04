load("//dandori/rules:files.bzl", "files")
load("//dandori/rules:nix.bzl", "nix_fmt")

# The flake's files, which no other target holds: `flake-fmt` checks them (nixfmt).
nix_fmt(
    name = "flake",
    srcs = [
        "flake.nix",
        "nix/package.nix",
    ],
)

# The workspace's manifests, for tests/versions.
files(
    name = "manifests",
    srcs = [
        "Cargo.toml",
        "oroshi-nix/Cargo.toml",
        "oroshi-server/Cargo.toml",
        "oroshi-store/Cargo.toml",
    ],
)
