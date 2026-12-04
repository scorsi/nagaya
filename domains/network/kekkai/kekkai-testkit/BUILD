load("//dandori/rules:rust.bzl", "rust_binary")

# The system tests' tools (ADR 0035).
rust_binary(
    name = "kekkai-testkit",
    srcs = ["Cargo.toml"] + glob(["src/**/*.rs"]),
    visibility = ["//kekkai/tests/..."],
    deps = ["//kekkai/kekkai-core"],
)
