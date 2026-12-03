load("//dandori/rules:go.bzl", "go_binary", "go_test")

# The system test driver (ADR 0007): Go primitives, driver.lua over them.
go_binary(
    name = "dandori-driver",
    srcs = glob(
        ["*.go"],
        exclude = ["*_test.go"],
    ) + ["driver.lua"],
    # Every system_test depends on it.
    visibility = ["public"],
    deps = ["//dandori:mod"],
)

go_test(
    name = "dandori-driver_test",
    srcs = glob(["*.go"]) + ["driver.lua"],
    deps = ["//dandori:mod"],
)
