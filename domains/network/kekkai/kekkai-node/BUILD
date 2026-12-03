load("//dandori/rules:files.bzl", "files")
load("//dandori/rules:rust.bzl", "rust_binary", "rust_test")

rust_binary(
    name = "kekkai-node",
    srcs = ["Cargo.toml"] + glob(["src/**/*.rs"]),
    deps = [
        "//kekkai/kekkai-control",
        "//kekkai/kekkai-core",
        "//kekkai/kekkai-io",
    ],
)

rust_test(
    name = "kekkai-node_test",
    srcs = [],
    deps = [":kekkai-node"],
)

# Shared with kekkai-lighthouse and kekkai-relay through #[path].
files(
    name = "log",
    srcs = ["src/log.rs"],
)
