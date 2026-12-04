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
        "//masu/masu-cli",
        "//nisshi/nisshi-cli",
        "//oroshi/fixtures:tls-boundary",
        "//oroshi/nix/modules",
        "//oroshi/oroshi-server",
        "//oroshi/tests/common",
    ],
)
