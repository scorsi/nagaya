# Lua lints (ADR 0007): lua-language-server --check over the target's Lua files and those of its
# `files` deps (dandori's library and the repository's .luarc.json among them), laid out as in
# the repository, so requires resolve and settings apply as in the editor. Any warning fails
# the build; the output is the proof none was found.
{
  pkgs,
  drvName,
  srcs,
  deps,
  ...
}:
let
  inherit (pkgs) lib;
  trees =
    lib.optional (srcs != null) srcs
    ++ map (d: d.outPath) (lib.filter (d: d.dandoriFiles or false) deps);
in
pkgs.runCommand drvName { nativeBuildInputs = [ pkgs.lua-language-server ]; } ''
  export HOME=$TMPDIR
  mkdir tree
  for t in ${lib.escapeShellArgs trees}; do
    cp -rT --no-preserve=mode "$t" tree
  done
  cd tree
  lua-language-server --check=. --configpath=$PWD/.luarc.json --checklevel=Warning \
    --logpath=$TMPDIR/luals --metapath=$TMPDIR/meta > $TMPDIR/check.log 2>&1 || true
  sed 's/\x1b\[[0-9;]*m//g' $TMPDIR/check.log | tr '\r' '\n' | grep -E '\] |Diagnosis'
  grep -q 'no problems found' $TMPDIR/check.log
  touch $out
''
