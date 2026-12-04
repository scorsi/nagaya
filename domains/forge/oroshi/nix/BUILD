load("//dandori/rules:files.bzl", "files")
load("//dandori/rules:nix.bzl", "nix_fmt", "nix_test")

# The NixOS module, for its checks and the system tests' machines.
files(
    name = "module",
    srcs = ["module.nix"],
    visibility = ["//oroshi/..."],
)

# The documented configuration, which the server's tests parse.
files(
    name = "example",
    srcs = ["example.toml"],
)

# Test-only signing keys (fixtures/tls-boundary/GENERATED.txt).
files(
    name = "fixtures",
    srcs = glob(["fixtures/**"]),
)

# The module's evaluations, generated files and refusals.
nix_test(
    name = "module-checks",
    srcs = ["module-checks.nix"],
    expr = "module-checks.nix",
    deps = [
        ":module",
        "//oroshi/oroshi-server",
    ],
)

nix_fmt(
    name = "package",
    srcs = ["package.nix"],
)
