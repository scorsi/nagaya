load("//tooling/dandori/rules:nix.bzl", "nix_test")

# The module evaluates in a NixOS system.
nix_test(
    name = "modules-eval",
    srcs = ["modules-eval.nix"],
    expr = "modules-eval.nix",
    deps = [
        "//domains/observability/nisshi/nisshi-cli",
        "//domains/observability/nisshi/nisshi-store",
        "//domains/observability/nisshi/nix/modules",
    ],
)
