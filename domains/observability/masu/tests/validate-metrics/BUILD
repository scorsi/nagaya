load("//dandori/rules:nix.bzl", "nix_test")

# `masu validate --metrics` accepts every valid exposition fixture.
nix_test(
    name = "validate-metrics",
    srcs = ["validate-metrics.nix"],
    expr = "validate-metrics.nix",
    deps = [
        "//masu/fixtures",
        "//masu/masu-cli",
    ],
)
