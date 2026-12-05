load("//tooling/dandori/rules:rust.bzl", "rust_binary", "rust_test")

rust_binary(
    name = "masu-store",
    srcs = ["Cargo.toml"] + glob(["src/**/*.rs"]),
    # hikyaku's system tests run a real store (M2).
    visibility = [
        "//domains/observability/hikyaku/...",
        "//domains/observability/masu/...",
    ],
    deps = ["//domains/observability/masu/masu-core"],
)

rust_test(
    name = "masu-store_test",
    srcs = [],
    deps = [":masu-store"],
)
