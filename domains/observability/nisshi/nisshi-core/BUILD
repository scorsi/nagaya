load("//dandori/rules:rust.bzl", "rust_library", "rust_test")

# build.rs compiles ../proto with protoc.
rust_library(
    name = "nisshi-core",
    srcs = [
        "Cargo.toml",
        "build.rs",
    ] + glob(["src/**/*.rs"]),
    tools = ["protobuf"],
    deps = ["//nisshi/proto:files"],
)

# Its unit tests and tests/fixtures.rs: every fixture line through the validator, every
# example of docs/log-schema.md a valid fixture (ADR 0004, 0011).
rust_test(
    name = "nisshi-core_test",
    srcs = glob(["tests/**"]),
    deps = [
        ":nisshi-core",
        "//nisshi/docs:log-schema",
        "//nisshi/fixtures:logs",
    ],
)
