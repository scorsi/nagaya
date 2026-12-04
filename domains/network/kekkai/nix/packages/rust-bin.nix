# A Rust binary of the workspace (the three daemons, the CLI), built by crane. kekkai-control
# includes the protos' generated code, which dandori's //kekkai/proto:proto-rust makes for its
# targets (rules/proto.nix): made here the same way, at the same path, before cargo builds.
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
  common = {
    pname = "kekkai-workspace";
    version = lib.fileContents ../../VERSION;
    strictDeps = true;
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
        (craneLib.fileset.commonCargoSources ../../kekkai-fuzz)
        ../../Cargo.toml
        ../../Cargo.lock
        # The protos only: proto/dandori-out is the working tree's link to generated code.
        (lib.fileset.fileFilter (f: f.hasExt "proto") ../../proto)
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
    nativeBuildInputs = [
      protobuf
      protoc-gen-prost
      protoc-gen-tonic
    ];
    preBuild = ''
      rm -rf proto/dandori-out
      mkdir -p proto/dandori-out/proto-rust
      cd proto
      protoc --include_imports --include_source_info \
        --descriptor_set_out=dandori-out/proto-rust/descriptors.bin \
        --prost_out=dandori-out/proto-rust --tonic_out=dandori-out/proto-rust \
        -I . $(find kekkai -name "*.proto")
      cd ..
    '';
    cargoArtifacts = craneLib.buildDepsOnly common;
    cargoExtraArgs = "-p ${crate}";
    meta.mainProgram = pname;
  }
)
