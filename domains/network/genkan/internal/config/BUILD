load("//tooling/dandori/rules:go.bzl", "go_library", "go_test")

go_library(
    name = "config",
    srcs = glob(
        ["*.go"],
        exclude = ["*_test.go"],
    ),
    deps = ["//domains/network/genkan:mod"],
)

go_test(
    name = "config_test",
    srcs = glob(["*_test.go"]),
    deps = [":config"],
)
