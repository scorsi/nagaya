load("//dandori/rules:nix.bzl", "nix_test")

# Valid fixtures satisfy schema/log-v1.json; invalid ones whose rule it can express do not.
nix_test(
    name = "schema",
    srcs = ["schema.nix"],
    expr = "schema.nix",
    deps = [
        "//nisshi/fixtures:logs",
        "//nisshi/schema",
    ],
)
