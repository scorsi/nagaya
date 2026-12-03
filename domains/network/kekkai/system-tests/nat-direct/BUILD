load("//dandori/rules:system_test.bzl", "system_test")

system_test(
    name = "nat-direct",
    srcs = glob([
        "*.json",
        "*.lua",
        "*.nix",
    ]),
    backend = "nspawn",
    machines = "machines.nix",
    script = "test.lua",
    deps = [
        "//kekkai/kekkai-cli",
        "//kekkai/kekkai-lighthouse",
        "//kekkai/kekkai-node",
        "//kekkai/nix/modules",
        "//kekkai/system-tests:common",
        "//masu/masu",
        "//nisshi/nisshi",
    ],
)
