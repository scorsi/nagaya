load("//dandori/rules:files.bzl", "files")
load("//dandori/rules:nix.bzl", "nix_fmt")

# The published rules (ADR 0009), read by masu-core's tests; fixtures/delivery/ mirrors nisshi's.
files(
    name = "fixtures",
    srcs = glob(["fixtures/**"]),
)

# The convention whose examples masu-core's tests validate (ADR 0005).
files(
    name = "convention",
    srcs = ["docs/metric-convention.md"],
)

# The flake's files, which no other target holds: `flake-fmt` checks them (nixfmt).
nix_fmt(
    name = "flake",
    srcs = ["flake.nix"] + glob(["nix/*.nix"]),
)
