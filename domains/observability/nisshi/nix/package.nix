# nisshi built by crane from the repository's Cargo workspace (../../../../tooling/nix/cargo-workspace.nix):
# the data CLI `nisshi` and the datastore `nisshi-store` (ADR 0016) in one package.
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
    pname = "nisshi";
    version = (lib.importTOML ../nisshi-cli/Cargo.toml).package.version;
    cargoExtraArgs = "--locked -p nisshi-cli -p nisshi-store";
  };
in
craneLib.buildPackage (
  common
  // workspace.generated
  // {
    cargoArtifacts = craneLib.buildDepsOnly common;
    doCheck = false; # the tests are dandori targets (BUILD files)
    meta = {
      description = "Log store of the observability stack";
      homepage = "https://github.com/scorsi/nisshi";
      mainProgram = "nisshi";
    };
  }
)
