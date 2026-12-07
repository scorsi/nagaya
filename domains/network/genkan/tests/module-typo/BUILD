load("//tooling/dandori/rules:nix.bzl", "nix_test")

# A typo in the configuration (`log.levle`) is refused: `genkan validate` fails its build.
nix_test(
    name = "module-typo",
    srcs = ["module-typo.nix"],
    expr = "module-typo.nix",
    deps = [
        "//domains/network/genkan/genkan-server",
        "//domains/network/genkan/nix:example",
        "//domains/network/genkan/nix:modules",
    ],
)
