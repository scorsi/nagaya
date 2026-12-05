load("//tooling/dandori/rules:rust.bzl", "rust_binary", "rust_test")

rust_binary(
    name = "kekkai-relay",
    srcs = ["Cargo.toml"] + glob(["src/**/*.rs"]),
    deps = [
        "//domains/network/kekkai/kekkai-control",
        "//domains/network/kekkai/kekkai-core",
        "//domains/network/kekkai/kekkai-io",
        "//domains/network/kekkai/kekkai-node:log",
    ],
)

rust_test(
    name = "kekkai-relay_test",
    srcs = [],
    deps = [":kekkai-relay"],
)
