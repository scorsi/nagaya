load("//dandori/rules:go.bzl", "go_library", "go_test")

go_library(
    name = "dandori-nixgen",
    srcs = glob(
        ["*.go"],
        exclude = ["*_test.go"],
    ),
    deps = [
        "//dandori:mod",
        "//dandori/dandori-graph",
    ],
)

go_test(
    name = "dandori-nixgen_test",
    srcs = glob(["*_test.go"]),
    deps = [":dandori-nixgen"],
)
