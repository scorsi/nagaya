# The masu workspace built by crane: the data CLI `masu`, datastore `masu-store` and reader `masu-query`
# (ADR 0012) in one package. masu-core includes the protos' generated code, which dandori's
# //masu/proto:ingest-rust and :query-rust makes for its targets: made here the same way, at the same path,
# before cargo builds. The test pusher of ADR 0009 is a dandori target (//masu/masu-pusher).
{
  lib,
  protobuf,
  protoc-gen-prost,
  openssl,
  craneLib,
}:
let
  common = {
    pname = "masu";
    version = (lib.importTOML ../Cargo.toml).workspace.package.version;
    strictDeps = true;
    nativeCheckInputs = [ openssl ]; # Test-only TLS peers generate ephemeral certificates.
    src = lib.fileset.toSource {
      root = ../.;
      fileset = lib.fileset.unions [
        (craneLib.fileset.commonCargoSources ../.)
        # The protos only: proto/dandori-out is the working tree's link to generated code.
        (lib.fileset.fileFilter (f: f.hasExt "proto") ../proto)
        # Tests read the fixtures and the convention's examples.
        ../fixtures
        ../docs/metric-convention.md
      ];
    };
  };
  # The libraries and options of //masu/proto (proto/BUILD).
  generated = {
    nativeBuildInputs = [
      protobuf
      protoc-gen-prost
    ];
    preBuild = ''
      rm -rf proto/dandori-out
      mkdir -p proto/dandori-out/ingest-rust proto/dandori-out/query-rust
      cd proto
      protoc --prost_out=dandori-out/ingest-rust --prost_opt=bytes=. -I . masu/v1/ingest.proto
      protoc --prost_out=dandori-out/query-rust \
        --prost_opt=bytes=.,btree_map=.masu.v1.QueryRequest.queries,btree_map=.masu.v1.QueryResponse.results \
        -I . masu/v1/query.proto
      cd ..
    '';
  };
  cargoArtifacts = craneLib.buildDepsOnly common;
in
craneLib.buildPackage (
  common
  // generated
  // {
    inherit cargoArtifacts;
    cargoExtraArgs = "--locked -p masu -p masu-store -p masu-query";
    doCheck = false; # the tests are dandori targets
    meta.mainProgram = "masu";
  }
)
