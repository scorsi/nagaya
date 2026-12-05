load("//tooling/dandori/rules:files.bzl", "files")

# The NixOS modules (services.masu, its query daemon, programs.masu), for tests/modules-eval and
# the system tests.
files(
    name = "modules",
    srcs = glob(["*.nix"]),
    # hikyaku's system tests run a real store (M2).
    visibility = [
        "//domains/observability/hikyaku/...",
        "//domains/observability/masu/...",
    ],
)
