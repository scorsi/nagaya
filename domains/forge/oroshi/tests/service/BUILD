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
        "//masu/masu-cli",
        "//nisshi/nisshi-cli",
        "//oroshi/nix/modules",
        "//oroshi/oroshi-server",
        "//oroshi/tests/common",
    ],
)
