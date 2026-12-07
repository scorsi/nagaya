load("//tooling/dandori/rules:go.bzl", "go_binary", "go_test")

go_binary(
    name = "genkan-server",
    srcs = glob(
        ["*.go"],
        exclude = ["*_test.go"],
    ),
    bin = "genkan",
    deps = [
        "//domains/network/genkan:mod",
        "//domains/network/genkan:version",
        "//domains/network/genkan/genkan-cert",
        "//domains/network/genkan/genkan-config",
        "//domains/network/genkan/genkan-logging",
        "//domains/network/genkan/genkan-metrics",
        "//domains/network/genkan/genkan-router",
    ],
)

go_test(
    name = "genkan-server_test",
    srcs = glob(["*.go"]),
    deps = [
        "//domains/network/genkan:mod",
        "//domains/network/genkan/genkan-cert",
        "//domains/network/genkan/genkan-config",
        "//domains/network/genkan/genkan-logging",
        "//domains/network/genkan/genkan-metrics",
        "//domains/network/genkan/genkan-router",
    ],
)
