"""Format checks: `<name>-fmt` runs, in check mode, the formatters a target's languages declare.

A language's rule file declares its formatter as a dict (RUST_FORMATTER in rust.bzl,
GO_FORMATTER in go.bzl, NIX_FORMATTER in nix.bzl): the extension it applies to, the nixpkgs
package and the command checking the tree's files of that extension. Rules holding several
languages (system_test, files) pass the formatters of each.
"""

load("//dandori/rules:primitive.bzl", "target")

def fmt_check(name, srcs, deps, formatters, visibility = None):
    """Makes `<name>-fmt` when srcs hold files a formatter applies to; `dandori test` runs it.

    deps: the target's; only its `files` deps reach the tree (a #[path] module, an imported
    NixOS module), and are checked as well, with the repository's settings (//:lint-config).
    """
    used = [f for f in formatters if [s for s in srcs if s.endswith(f["ext"])]]
    if not used:
        return
    target(
        name = name + "-fmt",
        kind = "fmt_lint",
        srcs = [s for s in srcs if [f for f in used if s.endswith(f["ext"])]],
        deps = deps + ["//:lint-config"],
        visibility = visibility,
        inputs = ["nixpkgs"],
        builder = "//dandori/rules:sh.nix",
        attrs = {
            "command": "\n".join([f["command"] for f in used]),
            "tools": [f["tool"] for f in used],
        },
    )
