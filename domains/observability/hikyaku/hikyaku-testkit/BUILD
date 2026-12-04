load("//dandori/rules:rust.bzl", "rust_binary", "rust_test")

# The system tests' tools (ADR 0002, amendment 2026-12-04), never deployed: `fakestore`.
rust_binary(
    name = "hikyaku-testkit",
    srcs = ["Cargo.toml"] + glob(["src/**/*.rs"]),
    visibility = ["//hikyaku/system-tests/..."],
)

rust_test(
    name = "hikyaku-testkit_test",
    srcs = [],
    deps = [":hikyaku-testkit"],
)
