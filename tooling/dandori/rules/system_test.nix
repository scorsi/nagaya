# System tests (ADR 0007). nixpkgs' test framework only builds the machines: its `containers`
# (the nspawn-container module) or its `nodes` (the qemu-vm module, with the backdoor shell),
# and the test network. dandori-driver boots them and runs the Lua script: containers in a build
# that is root in a user namespace (uid-range), VMs in one with /dev/kvm.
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
  vm = attrs.backend == "vm";
  driver = lib.findFirst (
    d: (d.name or "") == "dandori-driver"
  ) (throw "system_test: dandori-driver missing from deps") deps;

  # The deps' Rust crates under their crate names and their binaries' (`masu-cli` is also
  # `pkgs.masu`), as the product's modules find them; a Go binary under its name (`pkgs.genkan`).
  binaries = lib.filter (d: d ? dandoriCrate) deps;
  goBinaries = lib.filter (d: d ? dandoriBin) deps;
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
          main = if bins == [ ] || lib.elem d.dandoriCrate bins then d.dandoriCrate else lib.head bins;
        in
        [ (lib.nameValuePair d.dandoriCrate (withMainProgram d main)) ]
        ++ map (b: lib.nameValuePair b (withMainProgram d b)) (lib.remove d.dandoriCrate bins)
      ) binaries
      ++ map (d: lib.nameValuePair d.dandoriBin (withMainProgram d d.dandoriBin)) goBinaries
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

  definitions = import "${dir}/${attrs.machines}" {
    pkgs = testPkgs;
    inherit lib;
  };
  test = testPkgs.testers.runNixOSTest (
    {
      name = drvName;
      testScript = "";
    }
    // (if vm then { nodes = definitions; } else { containers = definitions; })
  );
  machines = if vm then test.config.nodes else test.config.containers;

  # What the script reads with dandori.data(): the machines' store paths become its inputs.
  data = lib.optionalAttrs (attrs.data or null != null) {
    DANDORI_DATA = pkgs.writeText "${drvName}-data.json" (
      builtins.toJSON (
        import "${dir}/${attrs.data}" {
          pkgs = testPkgs;
          inherit lib;
          nodes = machines;
        }
      )
    );
  };
  config = pkgs.writeText "${drvName}.json" (
    builtins.toJSON {
      script = "${dir}/${attrs.script}";
      inherit (attrs) backend;
      machines = lib.mapAttrs (
        _: c:
        if vm then
          "${c.system.build.vm}/bin/run-${c.system.name}-vm"
        else
          "${c.system.build.nspawn}/bin/run-${c.system.name}-nspawn"
      ) machines;
      vlans = lib.optionals vm (
        lib.unique (lib.concatMap (c: c.virtualisation.vlans) (lib.attrValues machines))
      );
    }
  );
in
# The output is the proof the test passed.
pkgs.runCommand drvName
  (
    {
      requiredSystemFeatures =
        if vm then
          [
            "kvm"
            "nixos-test"
          ]
        else
          [ "uid-range" ];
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
      ]
      ++ lib.optional vm pkgs.vde2;
    }
    // data
  )
  ''
    dandori-driver ${config}
    touch $out
  ''
