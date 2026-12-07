load("//tooling/dandori/rules:go.bzl", "go_binary", "go_test")

go_binary(
    name = "genkan",
    srcs = glob(
        ["*.go"],
        exclude = ["*_test.go"],
    ),
    deps = [
        "//domains/network/genkan:mod",
        "//domains/network/genkan:version",
        "//domains/network/genkan/internal/config",
        "//domains/network/genkan/internal/logging",
        "//domains/network/genkan/internal/metrics",
        "//domains/network/genkan/internal/serve",
    ],
)

go_test(
    name = "genkan_test",
    srcs = glob(["*.go"]),
    deps = [
        "//domains/network/genkan:mod",
        "//domains/network/genkan/internal/config",
        "//domains/network/genkan/internal/logging",
        "//domains/network/genkan/internal/metrics",
        "//domains/network/genkan/internal/serve",
    ],
)
