load("//dandori/rules:go.star", "go_library", "go_test")

go_library(
    name = "nixgen",
    srcs = glob(
        ["*.go"],
        exclude = ["*_test.go"],
    ),
    deps = [
        "//dandori:mod",
        "//dandori/internal/graph",
    ],
)

go_test(
    name = "nixgen_test",
    srcs = glob(["*_test.go"]),
    deps = [":nixgen"],
)
