"""System tests (ADR 0007): NixOS machines booted as systemd-nspawn containers or QEMU VMs, driven
by a Lua script through dandori-driver.

srcs holds the script, the machines file and what they read (the product's NixOS modules, Lua
modules the script requires). The machines file is a function `{ pkgs, lib }: { <name> = <NixOS
module>; }`; its pkgs has the deps' Rust binaries under their crate names, as the product's
modules expect them (`mkPackageOption pkgs "kekkai-node"`).
"""

load("//dandori/rules:check.bzl", "fmt_check")
load("//dandori/rules:lua.bzl", "lua_lint")
load("//dandori/rules:nix.bzl", "NIX_FORMATTER")
load("//dandori/rules:primitive.bzl", "target")

def system_test(name, srcs, script, machines, backend, data = None, deps = [], visibility = None):
    """backend: "nspawn" (containers, the build needs uid-range) or "vm" (QEMU, kvm), always
    spelled out: a VM only where a test needs what containers lack (specialisations, a kernel of
    its own, real devices).

    Also makes `<name>-lint`, LuaLS over its Lua files: a typo fails before any machine boots;
    and `<name>-fmt` (nixfmt over its machines).

    data: an optional file `{ pkgs, lib, nodes }: { ... }`, evaluated with the machines'
    configurations, whose JSON the script reads with dandori.data().
    """
    if backend not in ("nspawn", "vm"):
        fail("system_test %s: backend is \"nspawn\" or \"vm\", not %r" % (name, backend))
    fmt_check(name, srcs, deps, [NIX_FORMATTER], visibility)
    lua_lint(
        name = name + "-lint",
        srcs = [s for s in srcs if s.endswith(".lua")],
        # The Lua modules of its `files` deps (a product's shared helpers) are checked with it.
        deps = deps,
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
        attrs = {"backend": backend, "data": data, "machines": machines, "script": script},
    )
