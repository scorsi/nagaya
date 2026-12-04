load("//dandori/rules:nix.bzl", "nix_test")

# The real binary on every service-line fixture: verdict and reason.
nix_test(
    name = "fixtures-cli",
    srcs = ["fixtures-cli.nix"],
    expr = "fixtures-cli.nix",
    deps = [
        "//nisshi/fixtures:logs",
        "//nisshi/nisshi-cli",
    ],
)
