load("//dandori/rules:system_test.bzl", "system_test")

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
        "//nisshi/fixtures:delivery",
        "//nisshi/fixtures:logs",
        "//nisshi/nisshi-cli",
        "//nisshi/nisshi-store",
        "//nisshi/nisshi-testkit",
        "//nisshi/nix/modules",
        "//nisshi/tests/common",
    ],
)
