load("//tooling/dandori/rules:proto.bzl", "proto_library")

# The ingestion document (ADR 0003), a public contract: hikyaku pushes with it, without the
# query document's google.protobuf imports (and so without prost-types). `bytes` fields decode as
# `Bytes` slices of the body: no copy of each record.
proto_library(
    name = "ingest",
    srcs = ["masu/v1/ingest.proto"],
    rust_options = ["bytes=."],
    visibility = ["public"],
)

# The query document (ADR 0013), masu's own; its two maps keep their keys ordered. masu-core
# includes both libraries' code, never committed.
proto_library(
    name = "query",
    srcs = ["masu/v1/query.proto"],
    rust_options = [
        "bytes=.",
        "btree_map=.masu.v1.QueryRequest.queries",
        "btree_map=.masu.v1.QueryResponse.results",
    ],
)
