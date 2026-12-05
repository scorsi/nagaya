load("//tooling/dandori/rules:nix.bzl", "nix_test")

# `hikyaku check` accepts the ADR 0007 example and rejects each invalid fixture (M0).
nix_test(
    name = "config-fixtures",
    srcs = ["config-fixtures.nix"],
    expr = "config-fixtures.nix",
    deps = [
        "//domains/observability/hikyaku/fixtures:config",
        "//domains/observability/hikyaku/hikyaku-agent",
    ],
)
