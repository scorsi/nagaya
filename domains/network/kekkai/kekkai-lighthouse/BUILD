load("//tooling/dandori/rules:rust.bzl", "rust_binary", "rust_test")

rust_binary(
    name = "kekkai-lighthouse",
    srcs = ["Cargo.toml"] + glob(["src/**/*.rs"]),
    deps = [
        "//domains/network/kekkai/kekkai-control",
        "//domains/network/kekkai/kekkai-core",
        "//domains/network/kekkai/kekkai-io",
        "//domains/network/kekkai/kekkai-node:log",
    ],
)

rust_test(
    name = "kekkai-lighthouse_test",
    srcs = [],
    deps = [":kekkai-lighthouse"],
)
