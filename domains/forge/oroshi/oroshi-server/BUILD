load("//tooling/dandori/rules:rust.bzl", "rust_binary", "rust_test")

rust_binary(
    name = "oroshi-server",
    srcs = ["Cargo.toml"] + glob(["src/**/*.rs"]),
    deps = [
        "//domains/forge/oroshi/oroshi-nix",
        "//domains/forge/oroshi/oroshi-store",
    ],
)

# Its tests read oroshi-nix's narinfo vectors and nix/example.toml.
rust_test(
    name = "oroshi-server_test",
    srcs = glob(["tests/**"]),
    deps = [
        ":oroshi-server",
        "//domains/forge/oroshi/nix:example",
        "//domains/forge/oroshi/oroshi-nix:fixtures",
    ],
)
