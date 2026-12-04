load("//dandori/rules:nix.bzl", "nix_test")

# The module's evaluations, generated files and refusals.
nix_test(
    name = "modules-eval",
    srcs = ["modules-eval.nix"],
    expr = "modules-eval.nix",
    deps = [
        "//oroshi/nix/modules",
        "//oroshi/oroshi-server",
    ],
)
