# Nix tests: an expression of assertions over the target's files, its `files` deps and its Rust
# deps, giving the derivation that is the proof it passed.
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
  # The deps' Rust crates under their crate names and their binaries', as in system_test.nix.
  overlay =
    _: _:
    lib.listToAttrs (
      lib.concatMap (
        d:
        let
          bins = d.dandoriBins or [ ];
          entry =
            name: main:
            lib.nameValuePair name (
              d
              // {
                meta = (d.meta or { }) // {
                  mainProgram = main;
                };
              }
            );
          main = if bins == [ ] || lib.elem d.dandoriCrate bins then d.dandoriCrate else lib.head bins;
        in
        [ (entry d.dandoriCrate main) ] ++ map (b: entry b b) (lib.remove d.dandoriCrate bins)
      ) (lib.filter (d: d ? dandoriCrate) deps)
    );
  tree = sources (srcPaths ++ lib.concatMap (d: d.dandoriPaths or [ ]) deps);
  result = import "${tree}/${pkg}/${attrs.expr}" {
    pkgs = pkgs.extend overlay;
    inherit lib;
  };
in
if lib.isDerivation result then result else throw "nix_test: ${attrs.expr} gives no derivation"
