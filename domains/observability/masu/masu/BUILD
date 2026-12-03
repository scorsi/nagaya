load("//dandori/rules:rust.bzl", "rust_binary")

# The data CLI; `masu validate --metrics` checks other products' expositions in their system
# tests.
rust_binary(
    name = "masu",
    srcs = ["Cargo.toml"] + glob(["src/**/*.rs"]),
    visibility = ["//kekkai/system-tests/..."],
    deps = ["//masu/masu-core"],
)
