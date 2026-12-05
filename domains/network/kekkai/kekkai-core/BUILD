load("//tooling/dandori/rules:rust.bzl", "rust_library", "rust_test")

rust_library(
    name = "kekkai-core",
    srcs = ["Cargo.toml"] + glob(["src/**/*.rs"]),
)

rust_test(
    name = "kekkai-core_test",
    srcs = glob(["tests/**"]),
    deps = [
        ":kekkai-core",
        "//domains/network/kekkai/docs/spec/vectors",
    ],
)
