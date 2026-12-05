load("//tooling/dandori/rules:system_test.bzl", "system_test")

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
        "//domains/network/kekkai:version",
        "//domains/network/kekkai/kekkai-cli",
        "//domains/network/kekkai/kekkai-node",
        "//domains/network/kekkai/nix/modules",
    ],
)
