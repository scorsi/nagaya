load("//dandori/rules:system_test.bzl", "system_test")

# The driver's own system test: two bare machines on the test network.
system_test(
    name = "smoke",
    srcs = glob([
        "*.nix",
        "*.lua",
    ]),
    data = "data.nix",
    machines = "machines.nix",
    script = "smoke.lua",
)
