load("//tooling/dandori/rules:files.bzl", "files")

# The published rules (ADR 0009), read by masu-core's tests; delivery/ mirrors nisshi's.
files(
    name = "fixtures",
    srcs = glob(
        ["**"],
        exclude = ["BUILD"],
    ),
    # hikyaku's record builder runs records/ too.
    visibility = ["public"],
)
