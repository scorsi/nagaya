load("//tooling/dandori/rules:system_test.bzl", "system_test")

system_test(
    name = "rejected",
    srcs = glob([
        "*.lua",
        "*.nix",
    ]),
    backend = "nspawn",
    data = "data.nix",
    machines = "machines.nix",
    script = "test.lua",
    deps = [
        "//domains/observability/hikyaku/hikyaku-agent",
        "//domains/observability/hikyaku/hikyaku-testkit",
        "//domains/observability/hikyaku/nix/modules",
        "//domains/observability/hikyaku/tests/common",
        "//domains/observability/masu/masu-cli",
        "//domains/observability/masu/masu-store",
        "//domains/observability/masu/nix/modules",
        "//domains/observability/nisshi/nisshi-cli",
        "//domains/observability/nisshi/nisshi-store",
        "//domains/observability/nisshi/nix/modules",
    ],
)
