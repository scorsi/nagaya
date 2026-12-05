load("//tooling/dandori/rules:rust.bzl", "rust_binary")

# The system tests' pusher (ADR 0011, 0012), `nisshi-testpush`; never shipped. No test target:
# it reimplements nothing of its own (root ADR 0002).
rust_binary(
    name = "nisshi-testkit",
    srcs = ["Cargo.toml"] + glob(["src/**/*.rs"]),
    deps = ["//domains/observability/nisshi/nisshi-core"],
)
