"""Shell tests: a command over a tree of declared files, for checks no language rule covers."""

load("//tooling/dandori/rules:primitive.bzl", "target")

def sh_test(name, srcs, command, deps = [], tools = [], visibility = None):
    """Runs command with bash -euo pipefail, from the root of a tree laid out as the repository.

    The tree holds srcs and the files of its `files` deps, nothing else. tools: nixpkgs packages
    on its PATH (attribute paths, such as "buf" or "nodePackages.prettier").
    """
    target(
        name = name,
        kind = "sh_test",
        srcs = srcs,
        deps = deps,
        visibility = visibility,
        inputs = ["nixpkgs"],
        builder = "//tooling/dandori/rules:sh.nix",
        attrs = {"command": command, "tools": tools},
    )
