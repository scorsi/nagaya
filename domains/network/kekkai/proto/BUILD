load("//tooling/dandori/rules:proto.bzl", "proto_library")

# The control API (0015), linted by buf (:proto-lint); kekkai-control includes :proto-rust,
# never committed (0023).
proto_library(
    name = "proto",
    srcs = glob(["**/*.proto"]),
)
