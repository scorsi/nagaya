load("//tooling/dandori/rules:go.bzl", "go_binary")

# The system tests' tools (ADR 0002), never deployed: each former helper program is a subcommand
# (http-echo, tcp-echo, tcp-client, h2c server, h2c client).
go_binary(
    name = "genkan-testkit",
    srcs = glob(["*.go"]),
    deps = ["//domains/network/genkan:mod"],
)
