load("//tooling/dandori/rules:system_test.bzl", "system_test")

system_test(
    name = "certificates",
    srcs = glob([
        "*.json",
        "*.lua",
        "*.nix",
    ]),
    backend = "nspawn",
    data = "data.nix",
    machines = "machines.nix",
    script = "test.lua",
    deps = [
        "//domains/network/kekkai/kekkai-cli",
        "//domains/network/kekkai/kekkai-node",
        "//domains/network/kekkai/kekkai-testkit",
        "//domains/network/kekkai/nix/modules",
        "//domains/network/kekkai/tests/common",
        "//domains/observability/masu/masu-cli",
        "//domains/observability/nisshi/nisshi-cli",
    ],
)
