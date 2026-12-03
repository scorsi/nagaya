load("//dandori/rules:nix.bzl", "nix_test")
load("//dandori/rules:sh.bzl", "sh_test")

# The real binary on every service-line fixture: verdict and reason.
nix_test(
    name = "fixtures-cli",
    srcs = ["fixtures-cli.nix"],
    expr = "fixtures-cli.nix",
    deps = [
        "//nisshi/fixtures:logs",
        "//nisshi/nisshi",
    ],
)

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

# The module evaluates in a NixOS system.
nix_test(
    name = "module-eval",
    srcs = ["module-eval.nix"],
    expr = "module-eval.nix",
    deps = [
        "//nisshi/nisshi",
        "//nisshi/nisshi-store",
        "//nisshi/nix:module",
    ],
)

# Delivery scenarios use only the vocabulary of docs/delivery-scenarios.md.
sh_test(
    name = "delivery-scenarios",
    srcs = ["delivery-scenarios.jq"],
    command = """for f in nisshi/fixtures/delivery/*.json; do
  jq -e --arg name "$(basename "$f" .json)" -f nisshi/nix/tests/delivery-scenarios.jq "$f" >/dev/null \\
    || { echo "$f: not in the format of docs/delivery-scenarios.md"; exit 1; }
done""",
    tools = ["jq"],
    deps = ["//nisshi/fixtures:delivery"],
)
