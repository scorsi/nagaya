load("//tooling/dandori/rules:files.bzl", "files")
load("//tooling/dandori/rules:rust.bzl", "rust_library", "rust_test")

rust_library(
    name = "oroshi-nix",
    srcs = ["Cargo.toml"] + glob(["src/**/*.rs"]),
)

rust_test(
    name = "oroshi-nix_test",
    srcs = glob(["tests/**"]),
    deps = [":oroshi-nix"],
)

# The narinfo vectors, read by the store's and the server's tests and by the nix-cache system test.
files(
    name = "fixtures",
    srcs = glob(["tests/fixtures/**"]),
)
