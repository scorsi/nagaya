# The root Cargo workspace (ADR 0001) for the products' crane packages, until their packages are
# dandori targets: its manifests, lock and members' sources, and the protos' code, generated before
# cargo builds as dandori's proto_library targets make it (kekkai, masu and nisshi proto/BUILD).
# shortcut: every member's sources are in each package's source, so an edit in one product
# rebuilds the others' packages; upgrade when packages are dandori targets.
{
  lib,
  craneLib,
  protobuf,
  protoc-gen-prost,
  protoc-gen-tonic,
}:
let
  protos = dir: lib.fileset.fileFilter (f: f.hasExt "proto") dir;
in
{
  common = {
    strictDeps = true;
    src = lib.fileset.toSource {
      root = ../../.;
      fileset = lib.fileset.unions [
        ../../Cargo.toml
        ../../Cargo.lock
        (craneLib.fileset.commonCargoSources ../../domains/observability/hikyaku)
        (craneLib.fileset.commonCargoSources ../../domains/network/kekkai)
        (craneLib.fileset.commonCargoSources ../../domains/observability/masu)
        (craneLib.fileset.commonCargoSources ../../domains/observability/nisshi)
        (craneLib.fileset.commonCargoSources ../../domains/forge/oroshi)
        # oroshi-store compiles its schema in (include_str!).
        ../../domains/forge/oroshi/oroshi-store/src/schema.sql
        # The protos only: <dir>/dandori-out is the working tree's link to generated code.
        (protos ../../domains/network/kekkai/proto)
        (protos ../../domains/observability/masu/proto)
        (protos ../../domains/observability/nisshi/proto)
      ];
    };
  };

  # For the final build only: crane's dependency build has no protos.
  generated = {
    nativeBuildInputs = [
      protobuf
      protoc-gen-prost
      protoc-gen-tonic
    ];
    preBuild = ''
      gen() { # <proto dir> <library>-rust <prost options> <protos>...
        local dir=$1 out=$2 opts=$3
        shift 3
        rm -rf $dir/dandori-out/$out
        mkdir -p $dir/dandori-out/$out
        (cd $dir && protoc --prost_out=dandori-out/$out ''${opts:+--prost_opt=$opts} -I . "$@")
      }
      gen domains/observability/masu/proto ingest-rust bytes=. masu/v1/ingest.proto
      gen domains/observability/masu/proto query-rust \
        bytes=.,btree_map=.masu.v1.QueryRequest.queries,btree_map=.masu.v1.QueryResponse.results \
        masu/v1/query.proto
      gen domains/observability/nisshi/proto proto-rust bytes=. nisshi/v1/ingest.proto
      # kekkai's control API: server and client, and the descriptor set kekkai-control includes.
      gen domains/network/kekkai/proto proto-rust "" --tonic_out=dandori-out/proto-rust --include_imports \
        --include_source_info --descriptor_set_out=dandori-out/proto-rust/descriptors.bin \
        kekkai/control/v1/control.proto
    '';
  };
}
