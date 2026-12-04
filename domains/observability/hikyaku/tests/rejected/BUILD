load("//dandori/rules:system_test.bzl", "system_test")

system_test(
    name = "rejected",
    srcs = glob([
        "*.lua",
        "*.nix",
    ]),
    backend = "nspawn",
    data = "data.nix",
    machines = "machines.nix",
    script = "test.lua",
    deps = [
        "//hikyaku/hikyaku-agent",
        "//hikyaku/hikyaku-testkit",
        "//hikyaku/nix/modules",
        "//hikyaku/tests/common",
        "//masu/masu-cli",
        "//masu/masu-store",
        "//masu/nix/modules",
        "//nisshi/nisshi-cli",
        "//nisshi/nisshi-store",
        "//nisshi/nix/modules",
    ],
)
