load("//dandori/rules:rust.bzl", "rust_binary", "rust_test")

# The data CLI; `nisshi validate --logs` checks other products' logs in their system tests.
rust_binary(
    name = "nisshi",
    srcs = ["Cargo.toml"] + glob(["src/**/*.rs"]),
    visibility = [
        "//kekkai/system-tests/...",
        "//nisshi/...",
    ],
    deps = ["//nisshi/nisshi-core"],
)

rust_test(
    name = "nisshi_test",
    srcs = [],
    deps = [":nisshi"],
)
