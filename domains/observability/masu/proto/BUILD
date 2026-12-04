load("//dandori/rules:proto.bzl", "proto_library")

# The ingestion and query documents (ADRs 0003/0013); masu-core includes :proto-rust, never
# committed.
proto_library(
    name = "proto",
    srcs = glob(["**/*.proto"]),
    # `bytes` fields decode as `Bytes` slices of the body: no copy of each record; the two maps
    # keep their keys ordered.
    rust_options = [
        "bytes=.",
        "btree_map=.masu.v1.QueryRequest.queries",
        "btree_map=.masu.v1.QueryResponse.results",
    ],
    # A public contract: hikyaku pushes with it.
    visibility = ["public"],
)
