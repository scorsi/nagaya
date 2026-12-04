load("//dandori/rules:system_test.bzl", "system_test")

system_test(
    name = "tls-boundary",
    srcs = glob([
        "*.lua",
        "*.nix",
    ]),
    backend = "vm",
    machines = "machines.nix",
    script = "test.lua",
    deps = [
        "//masu/masu",
        "//nisshi/nisshi",
        "//oroshi/nix:fixtures",
        "//oroshi/nix:module",
        "//oroshi/oroshi-server",
        "//oroshi/system-tests:common",
    ],
)
