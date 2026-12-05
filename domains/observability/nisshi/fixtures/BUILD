load("//tooling/dandori/rules:files.bzl", "files")

# The log rules' executable definition (ADR 0004).
files(
    name = "logs",
    srcs = glob(["logs/**"]),
    # Other products' validators run them too (hikyaku).
    visibility = ["public"],
)

# The delivery scenarios (ADR 0012), mirrored with masu.
files(
    name = "delivery",
    srcs = glob(["delivery/**"]),
)
