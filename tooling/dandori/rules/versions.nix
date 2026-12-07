# One version per product (rules/rust.bzl, cargo_versions_test): every Cargo.toml and VERSION file
# of its `files` deps declares the same one. Read at evaluation, from a tree of declared files.
{
  pkgs,
  drvName,
  sources,
  deps,
  ...
}:
let
  inherit (pkgs) lib;
  paths = lib.concatMap (d: d.dandoriPaths or [ ]) deps;
  tree = sources paths;
  # Either kind of file may end its version with a newline.
  version =
    p:
    lib.trim (
      if baseNameOf p == "VERSION" then
        lib.fileContents "${tree}/${p}"
      else
        toString ((lib.importTOML "${tree}/${p}").package.version or "(none)")
    );
  declared = map (p: "${p}: ${version p}") paths;
  versions = lib.unique (map version paths);
in
if paths == [ ] then
  throw "${drvName}: no Cargo.toml or VERSION in its deps"
else if lib.length versions != 1 then
  throw "${drvName}: versions differ:\n${lib.concatLines declared}"
else
  pkgs.writeText drvName (lib.concatLines declared)
