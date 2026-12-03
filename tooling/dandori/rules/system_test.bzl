"""System tests (ADR 0007): NixOS machines booted as systemd-nspawn containers, driven by a Lua
script through dandori-driver.

srcs holds the script, the machines file and what they read (the product's NixOS modules, Lua
modules the script requires). The machines file is a function `{ pkgs, lib }: { <name> = <NixOS
module>; }`; its pkgs has the deps' Rust binaries under their crate names, as the product's
modules expect them (`mkPackageOption pkgs "kekkai-node"`).
"""

load("//dandori/rules:fmt.bzl", "fmt")
load("//dandori/rules:lua.bzl", "lua_lint")
load("//dandori/rules:primitive.bzl", "target")

def system_test(name, srcs, script, machines, deps = [], visibility = None):
    """Also makes `<name>-lint`, LuaLS over its Lua files: a typo fails before any machine boots;
    and `<name>-fmt` (fmt.bzl).
    """
    fmt(name, srcs, deps, visibility)
    lua_lint(
        name = name + "-lint",
        srcs = [s for s in srcs if s.endswith(".lua")],
        visibility = visibility,
    )
    target(
        name = name,
        kind = "system_test",
        srcs = srcs,
        deps = deps + ["//dandori/dandori-driver", ":" + name + "-lint"],
        visibility = visibility,
        inputs = ["nixpkgs"],
        builder = "//dandori/rules:system_test.nix",
        attrs = {"machines": machines, "script": script},
    )
