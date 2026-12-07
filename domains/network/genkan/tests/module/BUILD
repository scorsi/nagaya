load("//tooling/dandori/rules:nix.bzl", "nix_test")

# The sample configuration of nix/example.nix builds: `genkan validate` accepts its TOML.
nix_test(
    name = "module",
    srcs = ["module.nix"],
    expr = "module.nix",
    deps = [
        "//domains/network/genkan/genkan-server",
        "//domains/network/genkan/nix:example",
        "//domains/network/genkan/nix:modules",
    ],
)
