load("//tooling/dandori/rules:system_test.bzl", "system_test")

system_test(
    name = "delivery",
    srcs = glob([
        "*.lua",
        "*.nix",
        "*.py",
    ]),
    backend = "nspawn",
    data = "data.nix",
    machines = "machines.nix",
    script = "test.lua",
    deps = [
        "//domains/observability/masu/fixtures",
        "//domains/observability/masu/masu-cli",
        "//domains/observability/masu/masu-query",
        "//domains/observability/masu/masu-store",
        "//domains/observability/masu/masu-testkit",
        "//domains/observability/masu/nix/modules",
        "//domains/observability/masu/tests/common",
    ],
)
