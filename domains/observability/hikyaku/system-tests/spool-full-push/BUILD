load("//dandori/rules:system_test.bzl", "system_test")

system_test(
    name = "spool-full-push",
    srcs = glob([
        "*.lua",
        "*.nix",
    ]),
    backend = "nspawn",
    data = "data.nix",
    machines = "machines.nix",
    script = "test.lua",
    deps = [
        "//hikyaku",
        "//hikyaku:modules",
        "//hikyaku/system-tests:common",
        "//masu:modules",
        "//masu/masu",
        "//masu/masu-store",
        "//nisshi/nisshi",
        "//nisshi/nisshi-store",
        "//nisshi/nix:module",
    ],
)
