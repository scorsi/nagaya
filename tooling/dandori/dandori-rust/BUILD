load("//tooling/dandori/rules:go.bzl", "go_library", "go_test")

go_library(
    name = "dandori-rust",
    srcs = glob(
        ["*.go"],
        exclude = ["*_test.go"],
    ),
    deps = [
        "//tooling/dandori:mod",
        "//tooling/dandori/dandori-graph",
    ],
)

go_test(
    name = "dandori-rust_test",
    srcs = glob(["*_test.go"]),
    deps = [":dandori-rust"],
)
