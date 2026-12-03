# Shell tests: the command runs over a tree of the target's files and of its `files` deps, laid
# out as the repository and made at evaluation (lib.fileset). The output is the proof it passed.
{
  pkgs,
  drvName,
  srcPaths,
  sources,
  deps,
  attrs,
  ...
}:
let
  inherit (pkgs) lib;
  tree = sources (srcPaths ++ lib.concatMap (d: d.dandoriPaths or [ ]) deps);
  tools = map (t: lib.getAttrFromPath (lib.splitString "." t) pkgs) attrs.tools;
in
pkgs.runCommand drvName { nativeBuildInputs = tools; } ''
  export HOME=$TMPDIR
  cd ${tree}
  bash -euo pipefail -c ${lib.escapeShellArg attrs.command}
  touch $out
''
