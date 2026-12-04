load("//dandori/rules:nix.bzl", "nix_fmt", "nix_test")

nix_test(
    name = "versions",
    srcs = [
        "Cargo.toml",
        "oroshi-nix/Cargo.toml",
        "oroshi-server/Cargo.toml",
        "oroshi-store/Cargo.toml",
        "versions.nix",
    ],
    expr = "versions.nix",
    deps = ["//oroshi/oroshi-server"],
)

# The flake's file, which no other target holds.
nix_fmt(
    name = "flake",
    srcs = ["flake.nix"],
)
