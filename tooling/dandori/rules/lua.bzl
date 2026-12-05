"""Lua lints (ADR 0007): lua-language-server checks Lua files against dandori's library."""

load("//tooling/dandori/rules:primitive.bzl", "target")

def lua_lint(name, srcs, deps = [], visibility = None):
    """Fails on any LuaLS warning in srcs, the Lua files of its `files` deps and dandori's.

    `dandori test` runs it like a test.
    """
    target(
        name = name,
        kind = "lua_lint",
        srcs = srcs,
        # dandori's library, and the repository's .luarc.json, the editors' settings.
        deps = deps + ["//:lint-config", "//tooling/dandori/dandori-driver:lua"],
        visibility = visibility,
        inputs = ["nixpkgs"],
        builder = "//tooling/dandori/rules:lua.nix",
    )
