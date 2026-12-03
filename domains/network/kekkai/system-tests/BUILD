load("//dandori/rules:system_test.bzl", "system_test")

# kekkai's NixOS tests on dandori (dandori ADR 0007), one directory each; common.lua holds the
# helpers they share. The tests not ported yet are still root flake checks (nix/tests/).
system_test(
    name = "two-nodes",
    srcs = [
        "common.lua",
        "keys.json",
    ] + glob(["two-nodes/*"]),
    machines = "two-nodes/machines.nix",
    script = "two-nodes/test.lua",
    deps = [
        "//kekkai/kekkai-cli",
        "//kekkai/kekkai-node",
        "//kekkai/nix/modules",
    ],
)

system_test(
    name = "node-version",
    srcs = glob(["node-version/*"]),
    machines = "node-version/machines.nix",
    script = "node-version/test.lua",
    deps = [
        "//kekkai:version",
        "//kekkai/kekkai-cli",
        "//kekkai/kekkai-node",
        "//kekkai/nix/modules",
    ],
)

system_test(
    name = "certificates",
    srcs = [
        "common.lua",
        "keys.json",
    ] + glob(["certificates/*"]),
    data = "certificates/data.nix",
    machines = "certificates/machines.nix",
    script = "certificates/test.lua",
    deps = [
        "//kekkai/kekkai-cli",
        "//kekkai/kekkai-node",
        "//kekkai/kekkai-testkit",
        "//kekkai/nix/modules",
    ],
)
