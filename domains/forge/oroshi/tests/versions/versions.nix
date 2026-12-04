# One version for the workspace (0013): every member inherits it, and each binary prints it.
{ pkgs, lib }:
let
  workspace = (lib.importTOML ../../Cargo.toml).workspace;
in
assert lib.all (
  member: (lib.importTOML (../.. + "/${member}/Cargo.toml")).package.version.workspace or false
) workspace.members;
pkgs.runCommand "oroshi-versions" { } ''
  for binary in ${pkgs.oroshi-server}/bin/*; do
    test "$("$binary" --version)" = "$(basename "$binary") ${workspace.package.version}"
  done
  touch "$out"
''
