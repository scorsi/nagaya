load("//dandori/rules:files.bzl", "files")
load("//dandori/rules:proto.bzl", "proto_library")

# The ingestion API (ADR 0003), formatted and linted by buf (:proto-fmt, :proto-lint).
# shortcut: no generated code yet (languages = []): nisshi-core's build.rs still compiles
# :files with prost-build, until proto_library passes prost options (`bytes=.`).
proto_library(
    name = "proto",
    srcs = glob(["**/*.proto"]),
    languages = [],
)

files(
    name = "files",
    srcs = glob(["**/*.proto"]),
)
