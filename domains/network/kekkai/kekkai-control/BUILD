load("//dandori/rules:rust.bzl", "rust_library")

# build.rs compiles ../proto with protoc.
rust_library(
    name = "kekkai-control",
    srcs = [
        "Cargo.toml",
        "build.rs",
    ] + glob(["src/**/*.rs"]),
    tools = ["protobuf"],
    deps = ["//kekkai/proto"],
)
