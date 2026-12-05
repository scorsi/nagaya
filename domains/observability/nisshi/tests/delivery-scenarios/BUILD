load("//tooling/dandori/rules:sh.bzl", "sh_test")

# Delivery scenarios use only the vocabulary of docs/delivery-scenarios.md.
sh_test(
    name = "delivery-scenarios",
    srcs = ["delivery-scenarios.jq"],
    command = """for f in domains/observability/nisshi/fixtures/delivery/*.json; do
  jq -e --arg name "$(basename "$f" .json)" -f domains/observability/nisshi/tests/delivery-scenarios/delivery-scenarios.jq "$f" >/dev/null \\
    || { echo "$f: not in the format of docs/delivery-scenarios.md"; exit 1; }
done""",
    tools = ["jq"],
    deps = ["//domains/observability/nisshi/fixtures:delivery"],
)
