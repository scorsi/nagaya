load("//dandori/rules:nix.bzl", "nix_test")

# One version for the workspace (0013): every member inherits it, and each binary prints it.
nix_test(
    name = "versions",
    srcs = ["versions.nix"],
    expr = "versions.nix",
    deps = [
        "//oroshi:manifests",
        "//oroshi/oroshi-server",
    ],
)
