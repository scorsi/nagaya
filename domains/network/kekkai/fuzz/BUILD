load("//dandori/rules:rust.bzl", "rust_binary", "rust_test")

# The fuzz targets and the library replaying the committed corpus (ADR 0020).
rust_binary(
    name = "fuzz",
    srcs = ["Cargo.toml"] + glob([
        "src/**/*.rs",
        "fuzz_targets/*.rs",
    ]),
    crate = "kekkai-fuzz",
    deps = [
        "//kekkai/kekkai-core",
        "//kekkai/kekkai-io",
    ],
)

rust_test(
    name = "fuzz_test",
    srcs = glob(["corpus/**"]),
    crate = "kekkai-fuzz",
    deps = [":fuzz"],
)
