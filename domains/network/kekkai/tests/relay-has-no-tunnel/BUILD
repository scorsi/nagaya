load("//tooling/dandori/rules:nix.bzl", "nix_test")

# ADR 0014: kekkai-relay builds without kekkai-io's `tun` feature, which kekkai-node enables.
nix_test(
    name = "relay-has-no-tunnel",
    srcs = ["relay-has-no-tunnel.nix"],
    expr = "relay-has-no-tunnel.nix",
    deps = [
        "//domains/network/kekkai/kekkai-node",
        "//domains/network/kekkai/kekkai-relay",
    ],
)
