# masu built by crane from the repository's Cargo workspace (../../../../tooling/nix/cargo-workspace.nix): the
# data CLI `masu`, datastore `masu-store` and reader `masu-query` (ADR 0012) in one package. The
# test pusher of ADR 0009 is a dandori target (//domains/observability/masu/masu-testkit).
{
  lib,
  protobuf,
  protoc-gen-prost,
  protoc-gen-tonic,
  craneLib,
}:
let
  workspace = import ../../../../tooling/nix/cargo-workspace.nix {
    inherit
      lib
      craneLib
      protobuf
      protoc-gen-prost
      protoc-gen-tonic
      ;
  };
  common = workspace.common // {
    pname = "masu";
    version = (lib.importTOML ../masu-cli/Cargo.toml).package.version;
    cargoExtraArgs = "--locked -p masu-cli -p masu-store -p masu-query";
  };
in
craneLib.buildPackage (
  common
  // workspace.generated
  // {
    cargoArtifacts = craneLib.buildDepsOnly common;
    doCheck = false; # the tests are dandori targets
    meta.mainProgram = "masu";
  }
)
