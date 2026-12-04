load("//dandori/rules:nix.bzl", "nix_test")

# The module evaluates in a NixOS system.
nix_test(
    name = "modules-eval",
    srcs = ["modules-eval.nix"],
    expr = "modules-eval.nix",
    deps = [
        "//nisshi/nisshi-cli",
        "//nisshi/nisshi-store",
        "//nisshi/nix/modules",
    ],
)
