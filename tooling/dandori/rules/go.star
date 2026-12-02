"""Go rules (ADR 0004): the module is the compilation unit, the package the test unit."""

def _go(kind, name, srcs, deps, visibility):
    target(
        name = name,
        kind = kind,
        srcs = srcs,
        deps = deps,
        visibility = visibility,
        inputs = ["nixpkgs"],
    )

def go_library(name, srcs, deps = [], visibility = None):
    _go("go_library", name, srcs, deps, visibility)

def go_binary(name, srcs, deps = [], visibility = None):
    _go("go_binary", name, srcs, deps, visibility)

def go_test(name, srcs, deps = [], visibility = None):
    _go("go_test", name, srcs, deps, visibility)
