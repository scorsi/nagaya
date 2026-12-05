load("//tooling/dandori/rules:rust.bzl", "cargo_versions_test")

# One version for the product's crates (root ADR 0002).
cargo_versions_test(
    name = "versions",
    deps = ["//domains/observability/hikyaku:manifests"],
)
