load("//dandori/rules:go.star", "go_library", "go_test")

go_library(
    name = "dandori-graph",
    srcs = glob(
        ["*.go"],
        exclude = ["*_test.go"],
    ),
    deps = ["//dandori:mod"],
)

go_test(
    name = "dandori-graph_test",
    srcs = glob(["*_test.go"]),
    deps = [":dandori-graph"],
)
