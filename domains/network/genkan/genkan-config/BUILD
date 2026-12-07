load("//tooling/dandori/rules:go.bzl", "go_library", "go_test")

go_library(
    name = "genkan-config",
    srcs = glob(
        ["*.go"],
        exclude = ["*_test.go"],
    ),
    deps = ["//domains/network/genkan:mod"],
)

go_test(
    name = "genkan-config_test",
    srcs = glob(["*_test.go"]),
    deps = [":genkan-config"],
)
