# System tests (ADR 0007). nixpkgs' test framework only builds the machines (its `containers`:
# the nspawn-container module and the test network); dandori-driver boots them and runs the Lua
# script, in a build that is root in a user namespace (the `uid-range` system feature).
{
  pkgs,
  drvName,
  pkg,
  srcPaths,
  sources,
  deps,
  attrs,
  ...
}:
let
  inherit (pkgs) lib;
  driver = lib.findFirst (
    d: (d.name or "") == "dandori-driver"
  ) (throw "system_test: dandori-driver missing from deps") deps;

  # The deps' Rust binaries, under their crate names, as the product's modules find them.
  binaries = lib.filter (d: d ? dandoriCrate) deps;
  overlay =
    _: _:
    lib.listToAttrs (
      map (
        d:
        lib.nameValuePair d.dandoriCrate (
          d
          // {
            meta = (d.meta or { }) // {
              mainProgram = d.dandoriCrate;
            };
          }
        )
      ) binaries
    );
  testPkgs = pkgs.extend overlay;

  # Its lint, built first: a typo fails before any machine boots.
  lints = lib.filter (d: lib.hasSuffix "-lint" (d.name or "")) deps;

  # The test's files and those of its `files` deps (the product's NixOS modules), in one tree
  # laid out as the repository, so the machines file imports them by relative path. Made at
  # evaluation (lib.fileset): no import from derivation.
  tree = sources (srcPaths ++ lib.concatMap (d: d.dandoriPaths or [ ]) deps);
  dir = "${tree}/${pkg}";
  # The directories of its `files` deps' Lua modules, such as a product's common.lua.
  luaDirs = lib.unique (
    map dirOf (lib.filter (lib.hasSuffix ".lua") (lib.concatMap (d: d.dandoriPaths or [ ]) deps))
  );
  test = testPkgs.testers.runNixOSTest {
    name = drvName;
    containers = import "${dir}/${attrs.machines}" {
      pkgs = testPkgs;
      inherit lib;
    };
    testScript = "";
  };
  # What the script reads with dandori.data(): the machines' store paths become its inputs.
  data = lib.optionalAttrs (attrs.data or null != null) {
    DANDORI_DATA = pkgs.writeText "${drvName}-data.json" (
      builtins.toJSON (
        import "${dir}/${attrs.data}" {
          pkgs = testPkgs;
          inherit lib;
          nodes = test.config.containers;
        }
      )
    );
  };
  config = pkgs.writeText "${drvName}.json" (
    builtins.toJSON {
      script = "${dir}/${attrs.script}";
      machines = lib.mapAttrs (
        name: c: "${c.system.build.nspawn}/bin/run-${c.system.name}-nspawn"
      ) test.config.containers;
    }
  );
in
# The output is the proof the test passed.
pkgs.runCommand drvName
  (
    {
      requiredSystemFeatures = [ "uid-range" ];
      inherit lints;
      # What scripts require: the Lua modules of the test's package and of its `files` deps.
      LUA_PATH = lib.concatMapStringsSep ";" (d: "${d}/?.lua") (
        [ dir ] ++ map (d: "${tree}/${d}") luaDirs
      );
      nativeBuildInputs = [
        driver
        pkgs.systemd
        pkgs.util-linux
        pkgs.iproute2
        pkgs.bash
      ];
    }
    // data
  )
  ''
    dandori-driver ${config}
    touch $out
  ''
