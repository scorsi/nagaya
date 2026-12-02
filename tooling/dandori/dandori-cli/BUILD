load("//dandori/rules:go.star", "go_binary", "go_test")

go_binary(
    name = "dandori",
    srcs = glob(
        ["*.go"],
        exclude = ["*_test.go"],
    ),
    deps = [
        "//dandori:mod",
        "//dandori/dandori-graph",
        "//dandori/dandori-nixgen",
    ],
)

go_test(
    name = "dandori-cli_test",
    srcs = glob(["*.go"]),
    tools = ["git"],
    deps = [
        "//dandori:mod",
        "//dandori/dandori-graph",
        "//dandori/dandori-nixgen",
    ],
)
