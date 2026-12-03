load("//dandori/rules:files.bzl", "files")

# kekkai's NixOS tests on dandori (dandori ADR 0007), one directory each with its BUILD file;
# here, what they share. The tests not ported yet are still root flake checks (nix/tests/).
files(
    name = "common",
    srcs = [
        "common.lua",  # helpers of the scripts, require("common")
        "keys.json",  # the test vectors' keys, by role
        "nat.nix",  # the NAT tests' routers, lighthouse, relay and nodes
    ],
)
