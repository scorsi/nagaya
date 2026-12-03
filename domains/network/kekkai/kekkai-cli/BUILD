load("//dandori/rules:rust.bzl", "rust_binary", "rust_test")

rust_binary(
    name = "kekkai-cli",
    srcs = ["Cargo.toml"] + glob(["src/**/*.rs"]),
    crate = "kekkai",
    deps = [
        "//kekkai/kekkai-control",
        "//kekkai/kekkai-core",
    ],
)

rust_test(
    name = "kekkai-cli_test",
    srcs = glob([
        "tests/**",
        "testdata/**",
    ]),
    crate = "kekkai",
    deps = [
        ":kekkai-cli",
        "//kekkai/docs/spec/vectors",
    ],
)
