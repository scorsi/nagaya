load("//dandori/rules:rust.bzl", "rust_library", "rust_test")

# Includes the protos' generated code from //masu/proto:proto-rust.
rust_library(
    name = "masu-core",
    srcs = ["Cargo.toml"] + glob(["src/**/*.rs"]),
    deps = ["//masu/proto:proto-rust"],
)

rust_test(
    name = "masu-core_test",
    srcs = glob(["tests/**"]),
    deps = [
        ":masu-core",
        "//masu:convention",
        "//masu:fixtures",
    ],
)
