load("//dandori/rules:rust.bzl", "rust_binary", "rust_test")

rust_binary(
    name = "oroshi-server",
    srcs = ["Cargo.toml"] + glob(["src/**/*.rs"]),
    deps = [
        "//oroshi/oroshi-nix",
        "//oroshi/oroshi-store",
    ],
)

# Its tests read oroshi-nix's narinfo vectors and nix/example.toml.
rust_test(
    name = "oroshi-server_test",
    srcs = glob(["tests/**"]),
    deps = [
        ":oroshi-server",
        "//oroshi/nix:example",
        "//oroshi/oroshi-nix:fixtures",
    ],
)
