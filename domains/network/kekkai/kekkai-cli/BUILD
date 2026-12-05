load("//tooling/dandori/rules:rust.bzl", "rust_binary", "rust_test")

rust_binary(
    name = "kekkai-cli",
    srcs = ["Cargo.toml"] + glob(["src/**/*.rs"]),
    deps = [
        "//domains/network/kekkai/kekkai-control",
        "//domains/network/kekkai/kekkai-core",
    ],
)

rust_test(
    name = "kekkai-cli_test",
    srcs = glob([
        "tests/**",
        "testdata/**",
    ]),
    deps = [
        ":kekkai-cli",
        "//domains/network/kekkai/docs/spec/vectors",
    ],
)
