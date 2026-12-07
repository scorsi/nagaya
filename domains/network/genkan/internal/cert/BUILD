load("//tooling/dandori/rules:go.bzl", "go_library", "go_test")

go_library(
    name = "cert",
    srcs = glob(
        ["*.go"],
        exclude = ["*_test.go"],
    ),
    deps = [
        "//domains/network/genkan:mod",
        "//domains/network/genkan/internal/config",
    ],
)

go_test(
    name = "cert_test",
    srcs = glob(["*_test.go"]),
    deps = [":cert"],
)
