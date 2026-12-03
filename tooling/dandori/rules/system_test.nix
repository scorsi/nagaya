# System tests (ADR 0007). nixpkgs' test framework only builds the machines (its `containers`:
# the nspawn-container module and the test network); dandori-driver boots them and runs the Lua
# script, in a build that is root in a user namespace (the `uid-range` system feature).
{
  pkgs,
  drvName,
  pkg,
  srcs,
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

  dir = "${srcs}/${pkg}";
  test = testPkgs.testers.runNixOSTest {
    name = drvName;
    containers = import "${dir}/${attrs.machines}" {
      pkgs = testPkgs;
      inherit lib;
    };
    testScript = "";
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
  {
    requiredSystemFeatures = [ "uid-range" ];
    inherit lints;
    nativeBuildInputs = [
      driver
      pkgs.systemd
      pkgs.util-linux
      pkgs.iproute2
      pkgs.bash
    ];
  }
  ''
    dandori-driver ${config}
    touch $out
  ''
