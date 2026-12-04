# The nisshi workspace built by crane (ADR 0015): the data CLI `nisshi` and the datastore
# `nisshi-store` (ADR 0016) in one package. nisshi-core includes the protos' generated code,
# which dandori's //nisshi/proto:proto-rust makes for its targets (rules/proto.nix): made here
# the same way, at the same path, before cargo builds.
{
  lib,
  protobuf,
  protoc-gen-prost,
  craneLib,
}:
let
  common = {
    pname = "nisshi";
    version = (lib.importTOML ../Cargo.toml).workspace.package.version;
    strictDeps = true;
    src = lib.fileset.toSource {
      root = ../.;
      fileset = lib.fileset.unions [
        (craneLib.fileset.commonCargoSources ../.)
        # The protos only: proto/dandori-out is the working tree's link to generated code.
        (lib.fileset.fileFilter (f: f.hasExt "proto") ../proto)
        # Tests read the fixtures and the schema's examples.
        ../fixtures
        ../docs/log-schema.md
      ];
    };
  };
  cargoArtifacts = craneLib.buildDepsOnly common;
in
craneLib.buildPackage (
  common
  // {
    inherit cargoArtifacts;
    cargoExtraArgs = "--locked -p nisshi -p nisshi-store";
    nativeBuildInputs = [
      protobuf
      protoc-gen-prost
    ];
    preBuild = ''
      rm -rf proto/dandori-out
      mkdir -p proto/dandori-out/proto-rust
      cd proto
      protoc --prost_out=dandori-out/proto-rust --prost_opt=bytes=. -I . $(find nisshi -name "*.proto")
      cd ..
    '';
    doCheck = false; # the tests are dandori targets (BUILD files)
    meta = {
      description = "Log store of the observability stack";
      homepage = "https://github.com/scorsi/nisshi";
      mainProgram = "nisshi";
    };
  }
)
