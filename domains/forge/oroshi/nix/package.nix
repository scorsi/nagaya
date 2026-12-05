# oroshi-server built by crane from the repository's Cargo workspace (../../../../tooling/nix/cargo-workspace.nix).
{
  lib,
  craneLib,
  protobuf,
  protoc-gen-prost,
  protoc-gen-tonic,
  sqlite,
  pkg-config,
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
    pname = "oroshi-server";
    version = (lib.importTOML ../oroshi-server/Cargo.toml).package.version;
    buildInputs = [ sqlite ];
    nativeBuildInputs = [ pkg-config ];
    cargoExtraArgs = "--locked -p oroshi-server";
  };
in
craneLib.buildPackage (
  common
  // workspace.generated
  // {
    nativeBuildInputs = common.nativeBuildInputs ++ workspace.generated.nativeBuildInputs;
    cargoArtifacts = craneLib.buildDepsOnly common;
    doCheck = false; # Tests are dandori targets (rust_test).
    meta = {
      mainProgram = "oroshi-server";
      license = lib.licenses.asl20;
    };
  }
)
