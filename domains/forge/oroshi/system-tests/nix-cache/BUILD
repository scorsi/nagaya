load("//dandori/rules:system_test.bzl", "system_test")

system_test(
    name = "nix-cache",
    srcs = glob([
        "*.lua",
        "*.nix",
    ]),
    backend = "vm",
    data = "data.nix",
    machines = "machines.nix",
    script = "test.lua",
    deps = [
        "//masu/masu",
        "//nisshi/nisshi",
        "//oroshi/nix:module",
        "//oroshi/oroshi-nix:fixtures",
        "//oroshi/oroshi-server",
        "//oroshi/system-tests:common",
    ],
)
