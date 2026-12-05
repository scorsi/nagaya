load("//tooling/dandori/rules:rust.bzl", "rust_binary", "rust_test")

# The data CLI; `masu validate --metrics` checks other products' expositions in their system
# tests.
rust_binary(
    name = "masu-cli",
    srcs = ["Cargo.toml"] + glob(["src/**/*.rs"]),
    # Every house service's system tests validate their expositions with it.
    visibility = ["public"],
    deps = ["//domains/observability/masu/masu-core"],
)

# The query client's tests generate their TLS peers' certificates with openssl.
rust_test(
    name = "masu-cli_test",
    srcs = glob(["tests/**"]),
    tools = ["openssl"],
    deps = [":masu-cli"],
)
