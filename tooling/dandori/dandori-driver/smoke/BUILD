load("//tooling/dandori/rules:system_test.bzl", "system_test")

# The driver's own system test: two bare machines on the test network.
system_test(
    name = "smoke-nspawn",
    srcs = glob([
        "*.nix",
        "*.lua",
    ]),
    backend = "nspawn",
    data = "data.nix",
    machines = "machines.nix",
    script = "smoke.lua",
)

# The same machines and script as QEMU VMs: the vm backend's own test.
system_test(
    name = "smoke-vm",
    srcs = glob([
        "*.nix",
        "*.lua",
    ]),
    backend = "vm",
    data = "data.nix",
    machines = "machines.nix",
    script = "smoke.lua",
)
