load("//tooling/dandori/rules:rust.bzl", "rust_library", "rust_test")

# Includes the protos' generated code, //domains/observability/masu/proto:ingest-rust and :query-rust.
rust_library(
    name = "masu-core",
    srcs = ["Cargo.toml"] + glob(["src/**/*.rs"]),
    deps = [
        "//domains/observability/masu/proto:ingest-rust",
        "//domains/observability/masu/proto:query-rust",
    ],
)

rust_test(
    name = "masu-core_test",
    srcs = glob(["tests/**"]),
    deps = [
        ":masu-core",
        "//domains/observability/masu/docs:metric-convention",
        "//domains/observability/masu/fixtures",
    ],
)
