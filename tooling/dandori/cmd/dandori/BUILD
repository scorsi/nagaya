load("//dandori/rules:go.star", "go_binary", "go_test")

go_binary(
    name = "dandori",
    srcs = glob(
        ["*.go"],
        exclude = ["*_test.go"],
    ),
    deps = [
        "//dandori:mod",
        "//dandori/internal/graph",
        "//dandori/internal/nixgen",
    ],
)

go_test(
    name = "dandori_test",
    srcs = glob(["*.go"]),
    tools = ["git"],
    deps = [
        "//dandori:mod",
        "//dandori/internal/graph",
        "//dandori/internal/nixgen",
    ],
)
