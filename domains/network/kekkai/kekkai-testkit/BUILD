load("//tooling/dandori/rules:rust.bzl", "rust_binary")

# The system tests' tools (ADR 0035).
rust_binary(
    name = "kekkai-testkit",
    srcs = ["Cargo.toml"] + glob(["src/**/*.rs"]),
    visibility = ["//domains/network/kekkai/tests/..."],
    deps = ["//domains/network/kekkai/kekkai-core"],
)
