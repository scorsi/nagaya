load("//dandori/rules:nix.bzl", "nix_fmt")

# The flake's files, which no other target holds: `flake-fmt` checks them (nixfmt).
nix_fmt(
    name = "flake",
    srcs = [
        "flake.nix",
        "nix/modules.nix",
        "nix/package.nix",
        "nix/perSystem.nix",
    ],
)
