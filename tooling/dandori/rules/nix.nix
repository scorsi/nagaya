# Nix tests: an expression of assertions over the target's files, its `files` deps and its Rust
# and Go deps, giving the derivation that is the proof it passed.
{
  pkgs,
  pkg,
  srcPaths,
  sources,
  deps,
  attrs,
  ...
}:
let
  inherit (pkgs) lib;
  # The deps' Rust crates under their crate names and their binaries', and a Go binary under its
  # name (`pkgs.genkan-server`), as in system_test.nix.
  withMainProgram =
    d: name:
    d
    // {
      meta = (d.meta or { }) // {
        mainProgram = name;
      };
    };
  overlay =
    _: _:
    lib.listToAttrs (
      lib.concatMap (
        d:
        let
          bins = d.dandoriBins or [ ];
          entry = name: main: lib.nameValuePair name (withMainProgram d main);
          main = if bins == [ ] || lib.elem d.dandoriCrate bins then d.dandoriCrate else lib.head bins;
        in
        [ (entry d.dandoriCrate main) ] ++ map (b: entry b b) (lib.remove d.dandoriCrate bins)
      ) (lib.filter (d: d ? dandoriCrate) deps)
      ++ map (d: lib.nameValuePair d.dandoriBin (withMainProgram d d.dandoriBin)) (
        lib.filter (d: d ? dandoriBin) deps
      )
    );
  tree = sources (srcPaths ++ lib.concatMap (d: d.dandoriPaths or [ ]) deps);
  result = import "${tree}/${pkg}/${attrs.expr}" {
    pkgs = pkgs.extend overlay;
    inherit lib;
  };
in
if lib.isDerivation result then result else throw "nix_test: ${attrs.expr} gives no derivation"
