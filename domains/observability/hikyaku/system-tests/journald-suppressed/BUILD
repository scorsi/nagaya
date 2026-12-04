load("//dandori/rules:system_test.bzl", "system_test")

system_test(
    name = "journald-suppressed",
    srcs = glob([
        "*.lua",
        "*.nix",
    ]),
    backend = "nspawn",
    machines = "machines.nix",
    script = "test.lua",
    deps = [
        "//hikyaku",
        "//hikyaku:modules",
        "//hikyaku/system-tests:common",
        "//masu/masu",
        "//nisshi/nisshi",
    ],
)
