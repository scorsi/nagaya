load("//tooling/dandori/rules:go.bzl", "go_library", "go_test")

go_library(
    name = "genkan-router",
    srcs = glob(
        ["*.go"],
        exclude = ["*_test.go"],
    ),
    deps = [
        "//domains/network/genkan:mod",
        "//domains/network/genkan/genkan-logging",
        "//domains/network/genkan/genkan-metrics",
    ],
)

go_test(
    name = "genkan-router_test",
    srcs = glob(["*_test.go"]),
    deps = [":genkan-router"],
)
