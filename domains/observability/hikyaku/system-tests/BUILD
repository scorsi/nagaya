load("//dandori/rules:files.bzl", "files")

# hikyaku's NixOS tests on dandori (dandori ADR 0007), one directory each with its BUILD file;
# here, what they share.
files(
    name = "common",
    srcs = [
        "common.lua",  # helpers of the scripts, require("common")
        "common.nix",  # the agent's and the stores' machines
        "gen.nu",  # the line generator
    ],
)
