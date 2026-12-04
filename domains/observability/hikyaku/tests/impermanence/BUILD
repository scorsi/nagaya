load("//dandori/rules:system_test.bzl", "system_test")

system_test(
    name = "impermanence",
    srcs = glob([
        "*.lua",
        "*.nix",
    ]),
    backend = "vm",
    machines = "machines.nix",
    script = "test.lua",
    deps = [
        "//hikyaku/hikyaku-agent",
        "//hikyaku/nix/modules",
        "//hikyaku/tests/common",
        "//masu/masu-cli",
        "//nisshi/nisshi-cli",
    ],
)
