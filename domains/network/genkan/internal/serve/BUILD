load("//tooling/dandori/rules:go.bzl", "go_library", "go_test")

go_library(
    name = "serve",
    srcs = glob(
        ["*.go"],
        exclude = ["*_test.go"],
    ),
    deps = [
        "//domains/network/genkan:mod",
        "//domains/network/genkan/internal/cert",
        "//domains/network/genkan/internal/config",
        "//domains/network/genkan/internal/logging",
        "//domains/network/genkan/internal/metrics",
        "//domains/network/genkan/internal/router",
    ],
)

go_test(
    name = "serve_test",
    srcs = glob(["*_test.go"]),
    deps = [":serve"],
)
