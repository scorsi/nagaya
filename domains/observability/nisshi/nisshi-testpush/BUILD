load("//dandori/rules:rust.bzl", "rust_binary")

# The system tests' pusher (ADR 0011, 0012); never shipped.
rust_binary(
    name = "nisshi-testpush",
    srcs = ["Cargo.toml"] + glob(["src/**/*.rs"]),
    deps = ["//nisshi/nisshi-core"],
)
