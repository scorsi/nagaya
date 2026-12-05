load("//tooling/dandori/rules:files.bzl", "files")
load("//tooling/dandori/rules:go.bzl", "go_binary", "go_test")
load("//tooling/dandori/rules:lua.bzl", "lua_lint")

# The system test driver (ADR 0007): Go primitives (dandori.core, described for LuaLS by
# lua/dandori/core.lua) and the dandori Lua module over them.
go_binary(
    name = "dandori-driver",
    srcs = glob(
        ["*.go"],
        exclude = ["*_test.go"],
    ) + glob(["lua/**/*.lua"]),
    # Every system_test depends on it.
    visibility = ["public"],
    deps = ["//tooling/dandori:mod"],
)

go_test(
    name = "dandori-driver_test",
    srcs = glob(["*.go"]) + glob(["lua/**/*.lua"]),
    deps = ["//tooling/dandori:mod"],
)

# The dandori Lua module and the description of its Go primitives, for every Lua lint.
files(
    name = "lua",
    srcs = glob(["lua/**/*.lua"]),
    visibility = ["public"],
)

lua_lint(
    name = "lua_lint",
    srcs = [],
)
