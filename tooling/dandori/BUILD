load("//dandori/rules:go.star", "go_binary", "go_module", "go_test")

go_module(
    name = "mod",
    modules_hash = "",
)

go_binary(
    name = "dandori",
    srcs = glob(
        ["*.go"],
        exclude = ["*_test.go"],
    ),
    deps = [
        ":mod",
        "//dandori/graph",
        "//dandori/nixgen",
    ],
)

go_test(
    name = "dandori_test",
    srcs = glob(["*.go"]),
    tools = ["git"],
    deps = [
        ":mod",
        "//dandori/graph",
        "//dandori/nixgen",
    ],
)
