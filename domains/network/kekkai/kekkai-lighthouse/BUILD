load("//dandori/rules:rust.bzl", "rust_binary", "rust_test")

rust_binary(
    name = "kekkai-lighthouse",
    srcs = ["Cargo.toml"] + glob(["src/**/*.rs"]),
    deps = [
        "//kekkai/kekkai-control",
        "//kekkai/kekkai-core",
        "//kekkai/kekkai-io",
        "//kekkai/kekkai-node:log",
    ],
)

rust_test(
    name = "kekkai-lighthouse_test",
    srcs = [],
    deps = [":kekkai-lighthouse"],
)
