load("//dandori/rules:go.star", "go_binary", "go_test")

go_binary(
    name = "dandori",
    srcs = ["main.go"],
    deps = ["//dandori/graph"],
)

go_test(
    name = "dandori_test",
    srcs = ["main_test.go"],
    deps = [":dandori"],
)
