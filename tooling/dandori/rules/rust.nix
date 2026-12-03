# Rust targets (ADR 0004): one derivation per crate, from the crate graph crate2nix generated
# for the workspace (dandori-rust), features resolved per root crate as cargo does. Every
# workspace member is built from the tree of its declared files and of the `files` it uses,
# laid out as in the repository: `workspace_member` enters the crate, so `../proto` resolves.
{
  pkgs,
  drvName,
  kind,
  pkg,
  srcs,
  deps,
  attrs,
  cargo,
  ...
}:
let
  inherit (pkgs) lib;
  crate = if attrs.crate or null != null then attrs.crate else baseNameOf pkg;
  tools = map (t: pkgs.${t}) (attrs.tools or [ ]);
  files = lib.filter (d: d.dandoriFiles or false) deps;

  # Every crate reachable through deps, with the trees it is built from; for a test, its own
  # crate's entry comes from its library and gains the test's files.
  inherited = lib.foldl' (acc: d: acc // (d.dandoriCrates or { })) { } deps;
  own =
    inherited.${crate} or {
      trees = [ ];
      tools = [ ];
    };
  crates = inherited // {
    ${crate} = {
      member = lib.removePrefix "${cargo.dir}/" pkg;
      trees = lib.unique (own.trees ++ lib.optional (srcs != null) srcs ++ map (f: f.outPath) files);
      tools = lib.unique (own.tools ++ tools);
    };
  };

  tree =
    name: c:
    pkgs.runCommand "${name}-src" { } ''
      mkdir $out
      for t in ${lib.escapeShellArgs c.trees}; do
        cp -rT --no-preserve=mode "$t" $out
      done
    '';

  graph = import cargo.nix {
    inherit pkgs;
    defaultCrateOverrides = overrides;
  };
  overrides =
    pkgs.defaultCrateOverrides
    # A member no target declares would be built from its whole directory: refuse it.
    // lib.mapAttrs (
      name: _: _:
      throw "${name}: a workspace member without a dandori target (add its BUILD file)"
    ) graph.workspaceMembers
    // lib.mapAttrs (
      name: c: old:
      {
        src = "${tree name c}/${cargo.dir}";
        workspace_member = c.member;
        nativeBuildInputs = (old.nativeBuildInputs or [ ]) ++ c.tools;
      }
      # cargo never runs a `test = false` binary as a test (fuzz targets would fuzz forever);
      # crate2nix does not know the flag.
      // lib.optionalAttrs (kind == "rust_test" && name == crate && untested != [ ]) {
        crateBin = lib.filter (b: !lib.elem b.name untested) (old.crateBin or [ ]);
      }
    ) crates;

  # The tested crate's binaries declared `test = false`, read from its Cargo.toml among its
  # declared files (already in the store: no import from derivation).
  untested =
    let
      manifests = lib.filter builtins.pathExists (
        map (t: "${t}/${pkg}/Cargo.toml") crates.${crate}.trees
      );
      bins =
        if manifests == [ ] then
          [ ]
        else
          (builtins.fromTOML (builtins.readFile (lib.head manifests))).bin or [ ];
    in
    map (b: b.name) (lib.filter (b: !(b.test or true)) bins);

  build = graph.workspaceMembers.${crate}.build;
in
{
  rust_library = build;
  rust_binary = build;
  rust_test = build.override {
    runTests = true;
    testInputs = tools;
  };
}
.${kind} or (throw "rules/rust.nix: unknown kind ${kind}")
// {
  dandoriCrates = crates;
  dandoriCrate = crate;
}
