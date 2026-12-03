load("//dandori/rules:system_test.bzl", "system_test")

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
        "//kekkai/kekkai-cli",
        "//kekkai/kekkai-lighthouse",
        "//kekkai/kekkai-node",
        "//kekkai/kekkai-relay",
        "//kekkai/nix/modules",
        "//kekkai/system-tests:common",
    ],
)
