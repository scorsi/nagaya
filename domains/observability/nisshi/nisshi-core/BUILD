load("//tooling/dandori/rules:rust.bzl", "rust_library", "rust_test")

# The ingestion API's code comes from //domains/observability/nisshi/proto:proto-rust.
rust_library(
    name = "nisshi-core",
    srcs = ["Cargo.toml"] + glob(["src/**/*.rs"]),
    deps = ["//domains/observability/nisshi/proto:proto-rust"],
)

# Its unit tests and tests/fixtures.rs: every fixture line through the validator, every
# example of docs/log-schema.md a valid fixture (ADR 0004, 0011).
rust_test(
    name = "nisshi-core_test",
    srcs = glob(["tests/**"]),
    deps = [
        ":nisshi-core",
        "//domains/observability/nisshi/docs:log-schema",
        "//domains/observability/nisshi/fixtures:logs",
    ],
)
