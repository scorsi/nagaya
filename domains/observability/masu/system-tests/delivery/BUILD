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
        "//masu:fixtures",
        "//masu:modules",
        "//masu/masu",
        "//masu/masu-pusher",
        "//masu/masu-query",
        "//masu/masu-store",
        "//masu/system-tests:common",
    ],
)
