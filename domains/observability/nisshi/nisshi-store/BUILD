load("//dandori/rules:rust.bzl", "rust_binary", "rust_test")

# The datastore (ADR 0016).
rust_binary(
    name = "nisshi-store",
    srcs = ["Cargo.toml"] + glob(["src/**/*.rs"]),
    deps = ["//nisshi/nisshi-core"],
)

rust_test(
    name = "nisshi-store_test",
    srcs = glob(["tests/**"]),
    deps = [":nisshi-store"],
)
