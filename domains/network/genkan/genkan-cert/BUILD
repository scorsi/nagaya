load("//tooling/dandori/rules:go.bzl", "go_library", "go_test")

go_library(
    name = "genkan-cert",
    srcs = glob(
        ["*.go"],
        exclude = ["*_test.go"],
    ),
    deps = [
        "//domains/network/genkan:mod",
        "//domains/network/genkan/genkan-config",
    ],
)

go_test(
    name = "genkan-cert_test",
    srcs = glob(["*_test.go"]),
    deps = [":genkan-cert"],
)
