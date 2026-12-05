load("//tooling/dandori/rules:proto.bzl", "proto_library")

# The ingestion API (ADR 0003), formatted and linted by buf (:proto-fmt, :proto-lint);
# nisshi-core includes :proto-rust, never committed. `bytes` fields decode as `Bytes` slices of
# the body: no copy of each record.
proto_library(
    name = "proto",
    srcs = glob(["**/*.proto"]),
    rust_options = ["bytes=."],
    # A public contract: hikyaku pushes with it.
    visibility = ["public"],
)
