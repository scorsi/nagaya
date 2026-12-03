load("//dandori/rules:nix.bzl", "nix_test")
load("//dandori/rules:rust.bzl", "rust_binary", "rust_test")

rust_binary(
    name = "kekkai-relay",
    srcs = ["Cargo.toml"] + glob(["src/**/*.rs"]),
    deps = [
        "//kekkai/kekkai-control",
        "//kekkai/kekkai-core",
        "//kekkai/kekkai-io",
        "//kekkai/kekkai-node:log",
    ],
)

rust_test(
    name = "kekkai-relay_test",
    srcs = [],
    deps = [":kekkai-relay"],
)

nix_test(
    name = "relay-has-no-tunnel",
    srcs = ["relay-has-no-tunnel.nix"],
    expr = "relay-has-no-tunnel.nix",
    deps = [
        ":kekkai-relay",
        "//kekkai/kekkai-node",
    ],
)
