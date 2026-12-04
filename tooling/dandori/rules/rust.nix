# Rust targets (ADR 0004): one derivation per crate, from the crate graph crate2nix generated
# for the workspace (dandori-rust), features resolved per root crate as cargo does. Every
# workspace member is built from the tree of its declared files and of the `files` and generated
# code it uses, laid out as the repository: `workspace_member` (its repository path) enters the
# crate, so `../proto` and another product's `../../masu/...` resolve as they do for cargo.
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
  # Generated code (proto.nix), laid out as the repository like `files`; kept apart from them,
  # whose contents are read at evaluation (clippy.toml) when these are not built yet.
  generated = lib.filter (d: d ? dandoriGenerated) deps;
  # A clippy lint checks the crate as its target `of` builds it: a test lint, its tests.
  clippy = kind == "rust_clippy_lint";
  tested = kind == "rust_test" || (clippy && attrs.of == "rust_test");

  # The checked crate's compiler: clippy-driver, rustc with clippy's lints, warnings denied as
  # `cargo clippy -- --deny warnings` does; the repository's clippy.toml (//:lint-config) applies.
  clippyConfig = lib.findFirst (t: builtins.pathExists "${t}/clippy.toml") null (
    map (f: f.outPath) files
  );
  clippyRustc = pkgs.writeShellScriptBin "rustc" ''
    ${lib.optionalString (clippyConfig != null) "export CLIPPY_CONF_DIR=${clippyConfig}"}
    exec ${pkgs.clippy}/bin/clippy-driver "$@"
  '';

  # Every crate reachable through deps, with the trees it is built from; for a test, its own
  # crate's entry comes from its library and gains the test's files.
  inherited = lib.foldl' (acc: d: acc // (d.dandoriCrates or { })) { } deps;
  own =
    inherited.${crate} or {
      sources = [ ];
      trees = [ ];
      tools = [ ];
    };
  crates = inherited // {
    ${crate} =
      let
        # Declared files, read at evaluation (Cargo.toml); trees adds the generated code.
        sources = lib.unique (own.sources ++ lib.optional (srcs != null) srcs ++ map (f: f.outPath) files);
      in
      {
        member = pkg;
        inherit sources;
        trees = lib.unique (own.trees ++ sources ++ map (g: g.outPath) generated);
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
        src = tree name c;
        workspace_member = c.member;
        nativeBuildInputs = (old.nativeBuildInputs or [ ]) ++ c.tools;
      }
      # cargo never runs a `test = false` binary as a test (fuzz targets would fuzz forever);
      # crate2nix does not know the flag.
      // lib.optionalAttrs (tested && name == crate && untested != [ ]) {
        crateBin = lib.filter (b: !lib.elem b.name untested) (old.crateBin or [ ]);
      }
      // lib.optionalAttrs (clippy && name == crate) {
        # Without a `[lints]` table buildRustCrate caps every lint at allow, clippy's included.
        capLints = "forbid";
        extraRustcOpts = (old.extraRustcOpts or [ ]) ++ [
          "--deny"
          "warnings"
        ];
      }
    ) crates;

  # The tested crate's binaries declared `test = false`, read from its Cargo.toml among its
  # declared files (already in the store: no import from derivation).
  untested =
    let
      manifests = lib.filter builtins.pathExists (
        map (t: "${t}/${pkg}/Cargo.toml") crates.${crate}.sources
      );
      bins =
        if manifests == [ ] then
          [ ]
        else
          (builtins.fromTOML (builtins.readFile (lib.head manifests))).bin or [ ];
    in
    map (b: b.name) (lib.filter (b: !(b.test or true)) bins);

  build = graph.workspaceMembers.${crate}.build;

  # A clippy lint's build: the crate compiled by clippy-driver. buildRustCrate reads `rust` from the
  # crate's configuration before overrides apply, so it goes into crate2nix's configuration of
  # the crate; a test's lint builds the crate as its tests, with its dev-dependencies, as
  # crate2nix's runTests does but without running them.
  clippyBuild =
    let
      configs = graph.internal.crates // {
        ${crate} = graph.internal.crates.${crate} // {
          rust = clippyRustc;
        };
      };
      built =
        (graph.internal.builtRustCratesWithFeatures {
          packageId = crate;
          features = [ "default" ];
          crateConfigs = configs;
          buildRustCrateForPkgsFunc = p: (p.buildRustCrate.override { defaultCrateOverrides = overrides; });
          runTests = tested;
        }).crates.${crate};
    in
    if tested then
      built.override (_: {
        buildTests = true;
      })
    else
      built;
in
{
  rust_library = build;
  rust_binary = build;
  rust_test = build.override {
    runTests = true;
    testInputs = tools;
  };
  rust_clippy_lint = clippyBuild;
}
.${kind} or (throw "rules/rust.nix: unknown kind ${kind}")
// {
  dandoriCrates = crates;
  dandoriCrate = crate;
  # Its binaries' names: tests reach a crate by them too (`masu-cli` as `pkgs.masu`).
  dandoriBins = map (b: b.name) (graph.internal.crates.${crate}.crateBin or [ ]);
}
