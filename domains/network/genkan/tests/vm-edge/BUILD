load("//tooling/dandori/rules:system_test.bzl", "system_test")

system_test(
    name = "vm-edge",
    srcs = glob([
        "*.lua",
        "*.nix",
    ]),
    backend = "nspawn",
    data = "data.nix",
    machines = "machines.nix",
    script = "test.lua",
    deps = [
        "//domains/network/genkan/genkan-server",
        "//domains/network/genkan/nix:modules",
        "//domains/network/genkan/tests/vm-edge/backend",
        "//domains/network/genkan/tests/vm-edge/ssh_backend",
        "//domains/network/genkan/tests/vm-edge/ssh_client",
        "//domains/observability/masu/masu-cli",
        "//domains/observability/nisshi/nisshi-cli",
    ],
)
