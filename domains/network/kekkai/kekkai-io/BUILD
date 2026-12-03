load("//dandori/rules:rust.bzl", "rust_library", "rust_test")

rust_library(
    name = "kekkai-io",
    srcs = ["Cargo.toml"] + glob(["src/**/*.rs"]),
    deps = ["//kekkai/kekkai-core"],
)

rust_test(
    name = "kekkai-io_test",
    srcs = [],
    deps = [":kekkai-io"],
)
