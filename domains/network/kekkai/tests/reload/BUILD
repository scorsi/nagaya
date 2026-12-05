load("//tooling/dandori/rules:system_test.bzl", "system_test")

system_test(
    name = "reload",
    srcs = glob([
        "*.json",
        "*.lua",
        "*.nix",
    ]),
    backend = "vm",
    data = "data.nix",
    machines = "machines.nix",
    script = "test.lua",
    deps = [
        "//domains/network/kekkai/kekkai-cli",
        "//domains/network/kekkai/kekkai-lighthouse",
        "//domains/network/kekkai/kekkai-node",
        "//domains/network/kekkai/kekkai-relay",
        "//domains/network/kekkai/nix/modules",
        "//domains/network/kekkai/tests/common",
    ],
)
