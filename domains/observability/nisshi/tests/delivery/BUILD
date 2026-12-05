load("//tooling/dandori/rules:system_test.bzl", "system_test")

system_test(
    name = "delivery",
    srcs = glob([
        "*.lua",
        "*.nix",
    ]),
    backend = "vm",
    data = "data.nix",
    machines = "machines.nix",
    script = "test.lua",
    deps = [
        "//domains/observability/nisshi/fixtures:delivery",
        "//domains/observability/nisshi/fixtures:logs",
        "//domains/observability/nisshi/nisshi-cli",
        "//domains/observability/nisshi/nisshi-store",
        "//domains/observability/nisshi/nisshi-testkit",
        "//domains/observability/nisshi/nix/modules",
        "//domains/observability/nisshi/tests/common",
    ],
)
