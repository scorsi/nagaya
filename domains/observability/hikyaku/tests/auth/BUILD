load("//dandori/rules:system_test.bzl", "system_test")

system_test(
    name = "auth",
    srcs = glob([
        "*.lua",
        "*.nix",
    ]),
    backend = "vm",
    data = "data.nix",
    machines = "machines.nix",
    script = "test.lua",
    deps = [
        "//hikyaku/hikyaku-agent",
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
