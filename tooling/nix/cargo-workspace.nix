# The root Cargo workspace (ADR 0001) for the products' crane packages, until their packages are
# dandori targets: its manifests, lock and members' sources, and the protos' code, generated before
# cargo builds as dandori's proto_library targets make it (masu/proto/BUILD, nisshi/proto/BUILD).
# shortcut: every member's sources are in each package's source, so an edit in one product
# rebuilds the others' packages; upgrade when packages are dandori targets.
{
  lib,
  craneLib,
  protobuf,
  protoc-gen-prost,
}:
let
  protos = dir: lib.fileset.fileFilter (f: f.hasExt "proto") dir;
in
{
  common = {
    strictDeps = true;
    src = lib.fileset.toSource {
      root = ../.;
      fileset = lib.fileset.unions [
        ../Cargo.toml
        ../Cargo.lock
        (craneLib.fileset.commonCargoSources ../hikyaku)
        (craneLib.fileset.commonCargoSources ../masu)
        (craneLib.fileset.commonCargoSources ../nisshi)
        # The protos only: <dir>/dandori-out is the working tree's link to generated code.
        (protos ../masu/proto)
        (protos ../nisshi/proto)
      ];
    };
  };

  # For the final build only: crane's dependency build has no protos.
  generated = {
    nativeBuildInputs = [
      protobuf
      protoc-gen-prost
    ];
    preBuild = ''
      gen() { # <proto dir> <library>-rust <prost options> <protos>...
        local dir=$1 out=$2 opts=$3
        shift 3
        rm -rf $dir/dandori-out/$out
        mkdir -p $dir/dandori-out/$out
        (cd $dir && protoc --prost_out=dandori-out/$out --prost_opt=$opts -I . "$@")
      }
      gen masu/proto ingest-rust bytes=. masu/v1/ingest.proto
      gen masu/proto query-rust \
        bytes=.,btree_map=.masu.v1.QueryRequest.queries,btree_map=.masu.v1.QueryResponse.results \
        masu/v1/query.proto
      gen nisshi/proto proto-rust bytes=. nisshi/v1/ingest.proto
    '';
  };
}
