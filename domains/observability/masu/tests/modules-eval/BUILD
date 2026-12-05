load("//tooling/dandori/rules:nix.bzl", "nix_test")

# The modules in full NixOS systems: the datastore, a client-only and a query-only installation.
nix_test(
    name = "modules-eval",
    srcs = ["modules-eval.nix"],
    expr = "modules-eval.nix",
    deps = [
        "//domains/observability/masu/masu-cli",
        "//domains/observability/masu/nix/modules",
    ],
)
