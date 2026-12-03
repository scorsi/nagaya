load("//dandori/rules:rust.bzl", "rust_library")

# build.rs compiles ../proto with protoc.
rust_library(
    name = "masu-core",
    srcs = [
        "Cargo.toml",
        "build.rs",
    ] + glob(["src/**/*.rs"]),
    tools = ["protobuf"],
    deps = ["//masu/proto"],
)
