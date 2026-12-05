load("//tooling/dandori/rules:rust.bzl", "rust_library")

# The control API's generated code (0015), from //domains/network/kekkai/proto's proto library.
rust_library(
    name = "kekkai-control",
    srcs = ["Cargo.toml"] + glob(["src/**/*.rs"]),
    deps = ["//domains/network/kekkai/proto:proto-rust"],
)
