load("//tooling/dandori/rules:nix.bzl", "nix_test")

# Both modules evaluate, the rendered TOML passes `hikyaku check` (ADR 0007).
nix_test(
    name = "modules-eval",
    srcs = ["modules-eval.nix"],
    expr = "modules-eval.nix",
    deps = [
        "//domains/observability/hikyaku/hikyaku-agent",
        "//domains/observability/hikyaku/nix/modules",
    ],
)
