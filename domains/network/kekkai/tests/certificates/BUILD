load("//dandori/rules:system_test.bzl", "system_test")

system_test(
    name = "certificates",
    srcs = glob([
        "*.json",
        "*.lua",
        "*.nix",
    ]),
    backend = "nspawn",
    data = "data.nix",
    machines = "machines.nix",
    script = "test.lua",
    deps = [
        "//kekkai/kekkai-cli",
        "//kekkai/kekkai-node",
        "//kekkai/kekkai-testkit",
        "//kekkai/nix/modules",
        "//kekkai/tests/common",
        "//masu/masu-cli",
        "//nisshi/nisshi-cli",
    ],
)
