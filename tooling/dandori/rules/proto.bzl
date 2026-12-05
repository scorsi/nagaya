"""Protobuf (ADR 0012): protoc parses a library's protos once, into a descriptor set, and each
language's code is generated from it by nixpkgs' protoc plugins, in a target its consumers
depend on; no build.rs runs protoc.

Generated code is never committed: a `_gen` target's output is laid out as `<dir>/dandori-out/
<name>/`, where a consumer's build finds it, and `dandori test` and `dandori gen` link it there
in the working tree (a directory ignoring itself) for cargo and editors.
"""

load("//tooling/dandori/rules:primitive.bzl", "target")

def proto_library(name, srcs, languages = ["rust"], rust_options = [], visibility = None):
    """`<name>`: the descriptor set of srcs, imports and source info included. `<name>-rust`:
    prost's and tonic's code of it, the prost file of each package including the tonic one.
    Also `<name>-fmt` (buf format) and `<name>-lint` (buf lint, with the directory's buf.yaml).

    srcs: .proto files, imported relative to this directory. rust_options: protoc-gen-prost's
    options, as prost-build's (`bytes=.`, `btree_map=.pkg.Msg.field`).
    """
    target(
        name = name,
        kind = "proto_library",
        srcs = srcs,
        visibility = visibility,
        inputs = ["nixpkgs"],
        builder = "//tooling/dandori/rules:proto.nix",
    )
    target(
        name = name + "-fmt",
        kind = "fmt_lint",
        srcs = srcs,
        visibility = visibility,
        inputs = ["nixpkgs"],
        builder = "//tooling/dandori/rules:sh.nix",
        attrs = {
            "command": "find . -name '*.proto' -print0 | xargs -0 -n1 buf format --diff --exit-code",
            # dandori fmt, on the listed files ("$@"): buf formats one input at a time.
            "check": "for f; do buf format --diff --exit-code \"$f\"; done",
            "fix": "for f; do buf format -w \"$f\"; done",
            "tools": ["buf"],
        },
    )
    # buf lint, with the directory's buf.yaml when there is one.
    target(
        name = name + "-lint",
        kind = "proto_lint",
        srcs = srcs + glob(["buf.yaml"]),
        visibility = visibility,
        inputs = ["nixpkgs"],
        builder = "//tooling/dandori/rules:proto.nix",
    )
    for language in languages:
        # shortcut: Rust only; Go once a Go consumer of protos is a dandori target.
        if language != "rust":
            fail("proto_library %s: no %s code yet" % (name, language))
        target(
            name = name + "-rust",
            kind = "proto_rust_gen",
            attrs = {"options": rust_options},
            deps = [":" + name],
            visibility = visibility,
            inputs = ["nixpkgs"],
            builder = "//tooling/dandori/rules:proto.nix",
        )
