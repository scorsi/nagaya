load("//dandori/rules:files.bzl", "files")
load("//dandori/rules:nix.bzl", "nix_fmt")
load("//dandori/rules:sh.bzl", "sh_test")

# One version across VERSION and the Cargo workspace (0024).
sh_test(
    name = "versions-identical",
    srcs = [
        "Cargo.toml",
        "VERSION",
        "kekkai-cli/Cargo.toml",
        "kekkai-lighthouse/Cargo.toml",
        "kekkai-node/Cargo.toml",
        "kekkai-relay/Cargo.toml",
        "nix/checks/versions-identical.nu",
    ],
    command = "cd kekkai && nu nix/checks/versions-identical.nu",
    tools = ["nushell"],
)

# For the tests that check what the binaries print (system-tests/node-version).
files(
    name = "version",
    srcs = ["VERSION"],
    visibility = ["//kekkai/system-tests/..."],
)

# The flake's files, which no other target holds: `flake-fmt` checks them (nixfmt).
nix_fmt(
    name = "flake",
    srcs = [
        "flake.nix",
        "nix/modules.nix",
        "nix/overlay.nix",
        "nix/packages/rust-bin.nix",
        "nix/perSystem.nix",
    ],
)
