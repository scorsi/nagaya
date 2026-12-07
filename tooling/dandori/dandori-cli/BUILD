load("//tooling/dandori/rules:go.bzl", "go_binary", "go_test")

go_binary(
    name = "dandori",
    srcs = glob(
        ["*.go"],
        exclude = ["*_test.go"],
    ),
    deps = [
        "//tooling/dandori:mod",
        "//tooling/dandori:version",
        "//tooling/dandori/dandori-graph",
        "//tooling/dandori/dandori-nixgen",
        "//tooling/dandori/dandori-rust",
    ],
)

go_test(
    name = "dandori-cli_test",
    srcs = glob(["*.go"]),
    tools = ["git"],
    deps = [
        "//tooling/dandori:mod",
        "//tooling/dandori/dandori-graph",
        "//tooling/dandori/dandori-nixgen",
        "//tooling/dandori/dandori-rust",
    ],
)
