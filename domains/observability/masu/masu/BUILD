load("//dandori/rules:nix.bzl", "nix_test")
load("//dandori/rules:rust.bzl", "rust_binary", "rust_test")

# The data CLI; `masu validate --metrics` checks other products' expositions in their system
# tests.
rust_binary(
    name = "masu",
    srcs = ["Cargo.toml"] + glob(["src/**/*.rs"]),
    # Every house service's system tests validate their expositions with it.
    visibility = ["public"],
    deps = ["//masu/masu-core"],
)

# The query client's tests generate their TLS peers' certificates with openssl.
rust_test(
    name = "masu_test",
    srcs = glob(["tests/**"]),
    tools = ["openssl"],
    deps = [":masu"],
)

nix_test(
    name = "validate-metrics",
    srcs = ["validate-metrics.nix"],
    expr = "validate-metrics.nix",
    deps = [
        ":masu",
        "//masu:fixtures",
    ],
)
