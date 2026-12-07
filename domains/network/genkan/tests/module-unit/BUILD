load("//tooling/dandori/rules:nix.bzl", "nix_test")

# Assertions on the unit and the routes the module generates from nix/example.nix.
nix_test(
    name = "module-unit",
    srcs = ["module-unit.nix"],
    expr = "module-unit.nix",
    deps = [
        "//domains/network/genkan/genkan-server",
        "//domains/network/genkan/nix:example",
        "//domains/network/genkan/nix:modules",
    ],
)
