load("//tooling/dandori/rules:rust.bzl", "rust_binary", "rust_test")

# The data CLI; `nisshi validate --logs` checks other products' logs in their system tests.
rust_binary(
    name = "nisshi-cli",
    srcs = ["Cargo.toml"] + glob(["src/**/*.rs"]),
    # Every house service's system tests validate their logs with it.
    visibility = ["public"],
    deps = ["//domains/observability/nisshi/nisshi-core"],
)

rust_test(
    name = "nisshi-cli_test",
    srcs = [],
    deps = [":nisshi-cli"],
)
