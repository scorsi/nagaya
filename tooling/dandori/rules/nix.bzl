"""Nix: no build rule of its own (NixOS modules are `files`, machines are system tests'); the
check its files are formatted with."""

load("//dandori/rules:primitive.bzl", "target")

def nix_fmt(name, srcs, deps = [], visibility = None):
    """Makes `<name>-fmt`, nixfmt in check mode, when srcs hold .nix files.

    deps: the target's; its `files` deps reach the tree (an imported NixOS module) and are
    checked as well.
    """
    checked = [s for s in srcs if s.endswith(".nix")]
    if not checked:
        return
    target(
        name = name + "-fmt",
        kind = "fmt_lint",
        srcs = checked,
        deps = deps + ["//:lint-config"],
        visibility = visibility,
        inputs = ["nixpkgs"],
        builder = "//dandori/rules:sh.nix",
        attrs = {
            "command": "find . -name '*.nix' -print0 | xargs -0 nixfmt --check",
            "tools": ["nixfmt"],
        },
    )
