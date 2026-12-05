# A Rust binary of kekkai (the three daemons, the CLI), built by crane from the repository's Cargo
# workspace (../../../../../tooling/nix/cargo-workspace.nix), kekkai-control's protos generated there.
{
  lib,
  protobuf,
  protoc-gen-prost,
  protoc-gen-tonic,
  craneLib,
  pname,
  # The Cargo package, when its name is not the binary's (kekkai-cli builds `kekkai`).
  crate ? pname,
}:
let
  workspace = import ../../../../../tooling/nix/cargo-workspace.nix {
    inherit
      lib
      craneLib
      protobuf
      protoc-gen-prost
      protoc-gen-tonic
      ;
  };
  common = workspace.common // {
    inherit pname;
    version = lib.fileContents ../../VERSION;
    cargoExtraArgs = "--locked -p ${crate}";
  };
in
craneLib.buildPackage (
  common
  // workspace.generated
  // {
    cargoArtifacts = craneLib.buildDepsOnly common;
    doCheck = false; # the tests are dandori targets
    meta.mainProgram = pname;
  }
)
