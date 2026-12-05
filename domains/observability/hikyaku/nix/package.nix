# hikyaku built by crane from the repository's Cargo workspace (../../../../tooling/nix/cargo-workspace.nix);
# it includes masu's and nisshi's generated ingestion code, as its dandori targets do.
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
    pname = "hikyaku";
    version = (lib.importTOML ../hikyaku-agent/Cargo.toml).package.version;
    cargoExtraArgs = "--locked -p hikyaku-agent";
  };
in
craneLib.buildPackage (
  common
  // workspace.generated
  // {
    cargoArtifacts = craneLib.buildDepsOnly common;
    doCheck = false; # the tests are dandori targets
    meta.mainProgram = "hikyaku";
  }
)
