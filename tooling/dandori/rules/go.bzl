"""Go rules (ADR 0004): the module is the compilation unit, the package the test unit.

Every Go target depends on its module's go_module, which brings go.mod, go.sum and the
third-party modules.
"""

load("//tooling/dandori/rules:primitive.bzl", "glob", "target")

def go_fmt(name, srcs, deps = [], visibility = None):
    """Makes `<name>-fmt`, gofmt in check mode, when srcs hold .go files."""
    checked = [s for s in srcs if s.endswith(".go")]
    if not checked:
        return
    target(
        name = name + "-fmt",
        kind = "fmt_lint",
        srcs = checked,
        deps = deps + ["//:lint-config"],
        visibility = visibility,
        inputs = ["nixpkgs"],
        builder = "//tooling/dandori/rules:sh.nix",
        attrs = {
            "command": "out=$(find . -name '*.go' -print0 | xargs -0 gofmt -l); [ -z \"$out\" ] || { echo \"not gofmt-ed: $out\"; exit 1; }",
            # dandori fmt, on the listed files ("$@").
            "check": "out=$(gofmt -l \"$@\"); [ -z \"$out\" ] || { echo \"not gofmt-ed: $out\"; exit 1; }",
            "fix": "gofmt -w \"$@\"",
            "tools": ["go"],
        },
    )

def _go(kind, name, srcs, deps, visibility, attrs = {}):
    go_fmt(name, srcs, deps, visibility)
    target(
        name = name,
        kind = kind,
        srcs = srcs,
        deps = deps,
        visibility = visibility,
        inputs = ["nixpkgs"],
        builder = "//tooling/dandori/rules:go.nix",
        attrs = attrs,
    )

def go_module(name, modules_hash, visibility = None):
    """go.mod and go.sum; modules_hash is the hash of the third-party modules they lock."""
    _go("go_module", name, ["go.mod"] + glob(["go.sum"]), [], visibility, {"modules_hash": modules_hash})

def go_library(name, srcs, deps = [], visibility = None):
    _go("go_library", name, srcs, deps, visibility)

def go_binary(name, srcs, deps = [], visibility = None, bin = None):
    """bin: the binary's name when it differs from the target's (genkan-server builds genkan):
    the tests find the package under it."""
    _go("go_binary", name, srcs, deps, visibility, {"bin": bin} if bin else {})

def go_test(name, srcs, deps = [], tools = [], visibility = None):
    """tools: nixpkgs packages the tests run, such as git."""
    _go("go_test", name, srcs, deps, visibility, {"tools": tools})
