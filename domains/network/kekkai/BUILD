load("//dandori/rules:files.bzl", "files")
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
