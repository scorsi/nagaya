load("//dandori/rules:rust.bzl", "rust_binary", "rust_test")

# The agent, binary `hikyaku`; it includes the stores' generated ingestion code (pb.rs).
rust_binary(
    name = "hikyaku-agent",
    srcs = ["Cargo.toml"] + glob(["src/**/*.rs"]),
    # sekkeizu's hosts and the other products' system tests run it.
    visibility = ["public"],
    deps = [
        "//masu/proto:ingest-rust",
        "//nisshi/proto:proto-rust",
    ],
)

# Unit tests (config fixtures) and tests/fixtures.rs: the stores' fixtures, same verdicts (0008).
rust_test(
    name = "hikyaku-agent_test",
    srcs = glob(["tests/**"]),
    deps = [
        ":hikyaku-agent",
        "//hikyaku/fixtures:config",
        "//masu/fixtures",
        "//nisshi/fixtures:logs",
    ],
)
