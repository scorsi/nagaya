load("//tooling/dandori/rules:files.bzl", "files")

# What oroshi's tests share (root ADR 0002): the scripts' helpers, the module with the test's
# oroshi-server.
files(
    name = "common",
    srcs = [
        "common.lua",  # helpers of the scripts, require("common")
        "oroshi.nix",  # the module, with the test's oroshi-server
    ],
)
