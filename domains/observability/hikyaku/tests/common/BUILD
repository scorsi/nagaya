load("//tooling/dandori/rules:files.bzl", "files")

# What hikyaku's tests share (root ADR 0002): the scripts' helpers, the machines, the line
# generator.
files(
    name = "common",
    srcs = [
        "common.lua",  # helpers of the scripts, require("common")
        "common.nix",  # the agent's and the stores' machines
        "gen.nu",  # the line generator
    ],
)
