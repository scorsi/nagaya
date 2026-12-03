# Protobuf (ADR 0012). A proto_library is its descriptor set, protoc run once; a `_gen` target
# is the code nixpkgs' protoc plugins make of it, laid out as the repository at
# <pkg>/dandori-out/<name>, where consumers' builds and the working tree's link (dandori gen)
# find it.
{
  pkgs,
  kind,
  pkg,
  name,
  drvName,
  srcs,
  srcPaths,
  deps,
  attrs,
  ...
}:
let
  inherit (pkgs) lib;
  library = lib.findFirst (d: d ? dandoriProtos) (throw "${name}: no proto_library in deps") deps;
  # protoc-gen-prost options; none adds nothing to the command.
  prostOptions = lib.concatMapStrings (o: " --prost_opt=${lib.escapeShellArg o}") (
    attrs.options or [ ]
  );
in
{
  proto_library =
    pkgs.runCommand drvName { nativeBuildInputs = [ pkgs.protobuf ]; } ''
      mkdir $out
      cd ${srcs}/${pkg}
      protoc --include_imports --include_source_info --descriptor_set_out=$out/descriptors.bin \
        -I . ${lib.escapeShellArgs (map (lib.removePrefix "${pkg}/") srcPaths)}
    ''
    // {
      # The protos' names for protoc, relative to the import root.
      dandoriProtos = map (lib.removePrefix "${pkg}/") srcPaths;
    };

  # buf lint, from the directory of the protos and its buf.yaml.
  proto_lint = pkgs.runCommand drvName { nativeBuildInputs = [ pkgs.buf ]; } ''
    export HOME=$TMPDIR
    cd ${srcs}/${pkg}
    buf lint
    touch $out
  '';

  proto_rust_gen =
    pkgs.runCommand drvName
      {
        nativeBuildInputs = [
          pkgs.protobuf
          pkgs.protoc-gen-prost
          pkgs.protoc-gen-tonic
        ];
      }
      ''
        dir=$out/${pkg}/dandori-out/${name}
        mkdir -p $dir
        protoc --descriptor_set_in=${library}/descriptors.bin --prost_out=$dir --tonic_out=$dir${prostOptions} \
          ${lib.escapeShellArgs library.dandoriProtos}
        cp ${library}/descriptors.bin $dir/
      ''
    // {
      # A tree laid out as the repository, joined into a consumer's sources (rust.nix).
      dandoriGenerated = "${pkg}/dandori-out/${name}";
    };
}
.${kind} or (throw "rules/proto.nix: unknown kind ${kind}")
