load("//dandori/rules:system_test.bzl", "system_test")

system_test(
    name = "service",
    srcs = glob([
        "*.lua",
        "*.nix",
    ]),
    backend = "nspawn",
    machines = "machines.nix",
    script = "test.lua",
    deps = [
        "//masu/masu",
        "//nisshi/nisshi",
        "//oroshi/nix:module",
        "//oroshi/oroshi-server",
        "//oroshi/system-tests:common",
    ],
)
