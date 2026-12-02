load("//dandori/rules:go.star", "go_library", "go_test")

go_library(
    name = "graph",
    srcs = glob(
        ["*.go"],
        exclude = ["*_test.go"],
    ),
    deps = ["//dandori:mod"],
)

go_test(
    name = "graph_test",
    srcs = glob(["*_test.go"]),
    deps = [":graph"],
)
