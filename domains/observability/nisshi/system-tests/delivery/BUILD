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
        "//nisshi/nisshi",
        "//nisshi/nisshi-store",
        "//nisshi/nisshi-testpush",
        "//nisshi/nix:module",
        "//nisshi/system-tests:common",
    ],
)
