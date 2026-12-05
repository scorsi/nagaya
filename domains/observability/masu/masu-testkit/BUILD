load("//tooling/dandori/rules:rust.bzl", "rust_binary")

# The system tests' pusher (ADR 0009), `masu-testpush`; never shipped. No test target: it
# reimplements nothing of its own (root ADR 0002).
rust_binary(
    name = "masu-testkit",
    srcs = ["Cargo.toml"] + glob(["src/**/*.rs"]),
    deps = ["//domains/observability/masu/masu-core"],
)
