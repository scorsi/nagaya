load("//tooling/dandori/rules:rust.bzl", "rust_binary", "rust_test")

rust_binary(
    name = "masu-query",
    srcs = ["Cargo.toml"] + glob(["src/**/*.rs"]),
    deps = ["//domains/observability/masu/masu-core"],
)

rust_test(
    name = "masu-query_test",
    srcs = glob(["tests/**"]),
    deps = [":masu-query"],
)
