load("//tooling/dandori/rules:files.bzl", "files")
load("//tooling/dandori/rules:nix.bzl", "nix_fmt")

# For the tests that check what the binaries print (tests/node-version).
files(
    name = "version",
    srcs = ["VERSION"],
    visibility = ["//domains/network/kekkai/tests/..."],
)

# The flake module's files, which no other target holds: `flake-fmt` checks them (nixfmt).
nix_fmt(
    name = "flake",
    srcs = [
        "nix/flake-module.nix",
        "nix/modules.nix",
        "nix/overlay.nix",
        "nix/packages/rust-bin.nix",
        "nix/perSystem.nix",
    ],
)

# The crates' manifests and VERSION, for tests/versions.
files(
    name = "manifests",
    srcs = [
        "VERSION",
        "kekkai-cli/Cargo.toml",
        "kekkai-control/Cargo.toml",
        "kekkai-core/Cargo.toml",
        "kekkai-fuzz/Cargo.toml",
        "kekkai-io/Cargo.toml",
        "kekkai-lighthouse/Cargo.toml",
        "kekkai-node/Cargo.toml",
        "kekkai-relay/Cargo.toml",
        "kekkai-testkit/Cargo.toml",
    ],
)
