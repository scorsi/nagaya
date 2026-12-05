load("//tooling/dandori/rules:files.bzl", "files")

# What kekkai's tests share (root ADR 0002): the scripts' helpers, the keys, the NAT machines.
files(
    name = "common",
    srcs = [
        "common.lua",  # helpers of the scripts, require("common")
        "keys.json",  # the test vectors' keys, by role
        "nat.nix",  # the NAT tests' routers, lighthouse, relay and nodes
    ],
)
