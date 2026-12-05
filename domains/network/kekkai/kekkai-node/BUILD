load("//tooling/dandori/rules:files.bzl", "files")
load("//tooling/dandori/rules:rust.bzl", "rust_binary", "rust_test")

rust_binary(
    name = "kekkai-node",
    srcs = ["Cargo.toml"] + glob(["src/**/*.rs"]),
    deps = [
        "//domains/network/kekkai/kekkai-control",
        "//domains/network/kekkai/kekkai-core",
        "//domains/network/kekkai/kekkai-io",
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
