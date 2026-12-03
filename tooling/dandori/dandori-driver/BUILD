load("//dandori/rules:go.bzl", "go_binary", "go_test")

# The system test driver (ADR 0007): Go primitives (dandori.core, described for LuaLS by
# lua/dandori/core.lua) and the dandori Lua module over them.
go_binary(
    name = "dandori-driver",
    srcs = glob(
        ["*.go"],
        exclude = ["*_test.go"],
    ) + ["lua/dandori.lua"],
    # Every system_test depends on it.
    visibility = ["public"],
    deps = ["//dandori:mod"],
)

go_test(
    name = "dandori-driver_test",
    srcs = glob(["*.go"]) + ["lua/dandori.lua"],
    deps = ["//dandori:mod"],
)
