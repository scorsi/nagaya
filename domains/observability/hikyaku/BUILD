load("//dandori/rules:files.bzl", "files")
load("//dandori/rules:nix.bzl", "nix_fmt", "nix_test")
load("//dandori/rules:rust.bzl", "rust_binary", "rust_test")

# The agent; it includes the stores' generated ingestion code (pb.rs).
rust_binary(
    name = "hikyaku",
    srcs = ["Cargo.toml"] + glob(["src/**/*.rs"]),
    # sekkeizu's hosts and the other products' system tests run it.
    visibility = ["public"],
    deps = [
        "//masu/proto:ingest-rust",
        "//nisshi/proto:proto-rust",
    ],
)

# Unit tests (config fixtures) and tests/fixtures.rs: the stores' fixtures, same verdicts (0008).
rust_test(
    name = "hikyaku_test",
    srcs = glob([
        "fixtures/**",
        "tests/**",
    ]),
    deps = [
        ":hikyaku",
        "//masu:fixtures",
        "//nisshi/fixtures:logs",
    ],
)

# `hikyaku check` accepts the ADR 0007 example and rejects each invalid fixture (M0).
nix_test(
    name = "config-fixtures",
    srcs = ["nix/checks/config-fixtures.nix"] + glob(["fixtures/config/*.toml"]),
    expr = "nix/checks/config-fixtures.nix",
    deps = [":hikyaku"],
)

# Both modules evaluate, the rendered TOML passes `hikyaku check` (ADR 0007).
nix_test(
    name = "modules-eval",
    srcs = ["nix/checks/modules-eval.nix"],
    expr = "nix/checks/modules-eval.nix",
    deps = [
        ":hikyaku",
        ":modules",
    ],
)

# The NixOS and nix-darwin modules (ADR 0007), for nix/modules-eval and the system tests.
files(
    name = "modules",
    srcs = glob(["nix/modules/*.nix"]),
)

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
