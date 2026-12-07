load("//tooling/dandori/rules:system_test.bzl", "system_test")

system_test(
    name = "vm",
    srcs = glob([
        "*.go",
        "*.lua",
        "*.nix",
    ]),
    backend = "nspawn",
    data = "data.nix",
    machines = "machines.nix",
    script = "test.lua",
    deps = [
        "//domains/network/genkan/genkan-server",
        "//domains/network/genkan/genkan-testkit",
        "//domains/network/genkan/nix:modules",
        "//domains/observability/masu/masu-cli",
        "//domains/observability/nisshi/nisshi-cli",
    ],
)
