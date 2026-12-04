load("//dandori/rules:system_test.bzl", "system_test")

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
        "//masu/fixtures",
        "//masu/masu-cli",
        "//masu/masu-query",
        "//masu/masu-store",
        "//masu/masu-testkit",
        "//masu/nix/modules",
        "//masu/tests/common",
    ],
)
