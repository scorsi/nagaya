# A Rust binary of the workspace (the three daemons, the CLI), built by crane. kekkai-control's
# build.rs needs protoc (0023).
{
  lib,
  protobuf,
  craneLib,
  pname,
}:
let
  common = {
    pname = "kekkai-workspace";
    version = lib.fileContents ../../VERSION;
    strictDeps = true;
    nativeBuildInputs = [ protobuf ];
    PROTOC = "${protobuf}/bin/protoc";
    src = lib.fileset.toSource {
      root = ../..;
      fileset = lib.fileset.unions [
        (craneLib.fileset.commonCargoSources ../../kekkai-core)
        (craneLib.fileset.commonCargoSources ../../kekkai-io)
        (craneLib.fileset.commonCargoSources ../../kekkai-control)
        (craneLib.fileset.commonCargoSources ../../kekkai-node)
        (craneLib.fileset.commonCargoSources ../../kekkai-lighthouse)
        (craneLib.fileset.commonCargoSources ../../kekkai-relay)
        (craneLib.fileset.commonCargoSources ../../kekkai-cli)
        (craneLib.fileset.commonCargoSources ../../kekkai-testkit)
        # A workspace member must be present for cargo to load the manifest.
        (craneLib.fileset.commonCargoSources ../../fuzz)
        ../../Cargo.toml
        ../../Cargo.lock
        ../../proto
        # The CLI's tests read the shared keygen vectors and the status goldens (0033).
        ../../docs/spec/vectors
        ../../kekkai-cli/testdata
      ];
    };
  };
in
craneLib.buildPackage (
  common
  // {
    inherit pname;
    cargoArtifacts = craneLib.buildDepsOnly common;
    cargoExtraArgs = "-p ${pname}";
    meta.mainProgram = pname;
  }
)
