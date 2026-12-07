load("//tooling/dandori/rules:files.bzl", "files")
load("//tooling/dandori/rules:go.bzl", "go_module")

# The product's one version (ADR 0002): the binary built by dandori depends on it and prints it.
files(
    name = "version",
    srcs = ["VERSION"],
)

go_module(
    name = "mod",
    modules_hash = "sha256-Pq1C0tREfZw83uyIrTDFrPh53UyKoh8b1EyeR0AAk7M=",
)
