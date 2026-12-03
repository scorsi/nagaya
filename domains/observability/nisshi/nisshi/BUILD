load("//dandori/rules:rust.bzl", "rust_binary")

# The data CLI; `nisshi validate --logs` checks other products' logs in their system tests.
rust_binary(
    name = "nisshi",
    srcs = ["Cargo.toml"] + glob(["src/**/*.rs"]),
    visibility = ["//kekkai/system-tests/..."],
    deps = ["//nisshi/nisshi-core"],
)
