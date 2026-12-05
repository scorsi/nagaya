load("//tooling/dandori/rules:system_test.bzl", "system_test")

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
        "//domains/forge/oroshi/fixtures:tls-boundary",
        "//domains/forge/oroshi/nix/modules",
        "//domains/forge/oroshi/oroshi-server",
        "//domains/forge/oroshi/tests/common",
        "//domains/observability/masu/masu-cli",
        "//domains/observability/nisshi/nisshi-cli",
    ],
)
