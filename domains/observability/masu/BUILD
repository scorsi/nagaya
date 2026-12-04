load("//dandori/rules:files.bzl", "files")
load("//dandori/rules:nix.bzl", "nix_fmt")

# The published rules (ADR 0009), read by masu-core's tests; fixtures/delivery/ mirrors nisshi's.
files(
    name = "fixtures",
    srcs = glob(["fixtures/**"]),
    # hikyaku's record builder runs fixtures/records too.
    visibility = ["public"],
)

# The convention whose examples masu-core's tests validate (ADR 0005).
files(
    name = "convention",
    srcs = ["docs/metric-convention.md"],
)

# The NixOS modules (services.masu, its query daemon, programs.masu), for nix/modules-eval and
# the system tests.
files(
    name = "modules",
    srcs = [
        "nix/client.nix",
        "nix/module.nix",
        "nix/query.nix",
    ],
    # hikyaku's system tests run a real store (M2).
    visibility = [
        "//hikyaku/...",
        "//masu/...",
    ],
)

# The flake's files, which no other target holds: `flake-fmt` checks them (nixfmt).
nix_fmt(
    name = "flake",
    srcs = [
        "flake.nix",
        "nix/package.nix",
    ],
)
