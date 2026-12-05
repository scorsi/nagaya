load("//tooling/dandori/rules:rust.bzl", "rust_library", "rust_test")

rust_library(
    name = "oroshi-store",
    srcs = [
        "Cargo.toml",
        "src/schema.sql",
    ] + glob(["src/**/*.rs"]),
    deps = ["//domains/forge/oroshi/oroshi-nix"],
)

# Its unit tests read oroshi-nix's narinfo vectors.
rust_test(
    name = "oroshi-store_test",
    srcs = [],
    deps = [
        ":oroshi-store",
        "//domains/forge/oroshi/oroshi-nix:fixtures",
    ],
)
