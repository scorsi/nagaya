load("//dandori/rules:rust.bzl", "rust_binary", "rust_test")

rust_binary(
    name = "masu-store",
    srcs = ["Cargo.toml"] + glob(["src/**/*.rs"]),
    deps = ["//masu/masu-core"],
)

rust_test(
    name = "masu-store_test",
    srcs = [],
    deps = [":masu-store"],
)
