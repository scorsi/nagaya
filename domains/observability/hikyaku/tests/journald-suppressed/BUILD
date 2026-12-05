load("//tooling/dandori/rules:system_test.bzl", "system_test")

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
        "//domains/observability/hikyaku/hikyaku-agent",
        "//domains/observability/hikyaku/nix/modules",
        "//domains/observability/hikyaku/tests/common",
        "//domains/observability/masu/masu-cli",
        "//domains/observability/nisshi/nisshi-cli",
    ],
)
