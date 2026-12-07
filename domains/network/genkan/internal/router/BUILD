load("//tooling/dandori/rules:go.bzl", "go_library", "go_test")

go_library(
    name = "router",
    srcs = glob(
        ["*.go"],
        exclude = ["*_test.go"],
    ),
    deps = [
        "//domains/network/genkan:mod",
        "//domains/network/genkan/internal/logging",
        "//domains/network/genkan/internal/metrics",
    ],
)

go_test(
    name = "router_test",
    srcs = glob(["*_test.go"]),
    deps = [":router"],
)
