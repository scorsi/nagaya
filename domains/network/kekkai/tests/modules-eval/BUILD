load("//dandori/rules:nix.bzl", "nix_test")

# The modules evaluated against stubs and in NixOS systems, their config files checked by the
# binaries, the darwin activation run against a fake launchctl (0018, 0026).
nix_test(
    name = "modules-eval",
    srcs = ["modules-eval.nix"],
    expr = "modules-eval.nix",
    deps = [
        "//kekkai/kekkai-cli",
        "//kekkai/kekkai-lighthouse",
        "//kekkai/kekkai-node",
        "//kekkai/kekkai-relay",
        "//kekkai/nix/modules",
    ],
)
