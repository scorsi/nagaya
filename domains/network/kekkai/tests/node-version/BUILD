load("//dandori/rules:system_test.bzl", "system_test")

system_test(
    name = "node-version",
    srcs = glob([
        "*.json",
        "*.lua",
        "*.nix",
    ]),
    backend = "nspawn",
    machines = "machines.nix",
    script = "test.lua",
    deps = [
        "//kekkai:version",
        "//kekkai/kekkai-cli",
        "//kekkai/kekkai-node",
        "//kekkai/nix/modules",
    ],
)
