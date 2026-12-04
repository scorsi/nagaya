load("//dandori/rules:files.bzl", "files")

# oroshi's NixOS tests on dandori (dandori ADR 0007), one directory each with its BUILD file;
# here, what they share.
files(
    name = "common",
    srcs = [
        "common.lua",  # helpers of the scripts, require("common")
        "oroshi.nix",  # the module, with the test's oroshi-server
    ],
)
