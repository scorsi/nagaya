load("//dandori/rules:system_test.bzl", "system_test")

system_test(
    name = "fixtures",
    srcs = glob([
        "*.lua",
        "*.nix",
    ]),
    backend = "vm",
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
