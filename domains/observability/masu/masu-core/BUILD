load("//dandori/rules:rust.bzl", "rust_library", "rust_test")

# Includes the protos' generated code, //masu/proto:ingest-rust and :query-rust.
rust_library(
    name = "masu-core",
    srcs = ["Cargo.toml"] + glob(["src/**/*.rs"]),
    deps = [
        "//masu/proto:ingest-rust",
        "//masu/proto:query-rust",
    ],
)

rust_test(
    name = "masu-core_test",
    srcs = glob(["tests/**"]),
    deps = [
        ":masu-core",
        "//masu/docs:metric-convention",
        "//masu/fixtures",
    ],
)
