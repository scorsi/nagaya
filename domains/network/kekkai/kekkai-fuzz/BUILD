load("//dandori/rules:rust.bzl", "rust_binary", "rust_test")

# The fuzz targets and the library replaying the committed corpus (ADR 0020).
rust_binary(
    name = "kekkai-fuzz",
    srcs = ["Cargo.toml"] + glob([
        "src/**/*.rs",
        "fuzz_targets/*.rs",
    ]),
    deps = [
        "//kekkai/kekkai-core",
        "//kekkai/kekkai-io",
    ],
)

rust_test(
    name = "kekkai-fuzz_test",
    srcs = glob(["corpus/**"]),
    deps = [":kekkai-fuzz"],
)
