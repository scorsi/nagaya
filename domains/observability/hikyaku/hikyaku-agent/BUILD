load("//tooling/dandori/rules:rust.bzl", "rust_binary", "rust_test")

# The agent, binary `hikyaku`; it includes the stores' generated ingestion code (pb.rs).
rust_binary(
    name = "hikyaku-agent",
    srcs = ["Cargo.toml"] + glob(["src/**/*.rs"]),
    # The platform's hosts and the other products' system tests run it.
    visibility = ["public"],
    deps = [
        "//domains/observability/masu/proto:ingest-rust",
        "//domains/observability/nisshi/proto:proto-rust",
    ],
)

# Unit tests (config fixtures) and tests/fixtures.rs: the stores' fixtures, same verdicts (0008).
rust_test(
    name = "hikyaku-agent_test",
    srcs = glob(["tests/**"]),
    deps = [
        ":hikyaku-agent",
        "//domains/observability/hikyaku/fixtures:config",
        "//domains/observability/masu/fixtures",
        "//domains/observability/nisshi/fixtures:logs",
    ],
)
