# annai's outputs in the root flake (nagaya ADR 0003). nisshi and masu are still sub-flakes, read
# through `inputs` by the integration tests' validators.
{ inputs, lib, ... }:
let
  self = inputs.self;
  pkgsFor = system: inputs.nixpkgs.legacyPackages.${system};
  # Each check is exposed as `annai-<name>`, as the root flake named it; `annai` already is.
  prefix = lib.mapAttrs' (
    name: value: lib.nameValuePair (if lib.hasPrefix "annai" name then name else "annai-${name}") value
  );

  # ADR 0001: one tagged Zig release, the one the TOML dependency builds with (ADR 0003).
  envFor =
    system:
    inputs.zig2nix.outputs.zig-env.${system} {
      zig = inputs.zig2nix.outputs.packages.${system}.zig-0_16_0;
    };

  # No import-from-derivation: zig2nix would otherwise build zon2json, its target helper and
  # zon2nix at evaluation time, which a remote store (`--eval-store auto`) refuses to import.
  # So name, version, Zig target and dependencies are given here instead of computed by inputs.zig2nix.
  version = lib.head (
    builtins.match ".*\n    \\.version = \"([^\"]+)\".*" (builtins.readFile ../build.zig.zon)
  );
  # Static musl binary on Linux (ADR 0001).
  zigTargets = {
    aarch64-darwin = "aarch64-macos-none";
    aarch64-linux = "aarch64-linux-musl";
    x86_64-linux = "x86_64-linux-musl";
  };
  # Same derivation zon2nix generates from ../build.zig.zon2json-lock (Zig >= 0.16 layout: the
  # package tarballs under `$ZIG_GLOBAL_CACHE_DIR/p`), read with builtins.fromJSON instead.
  depsFor =
    system:
    let
      pkgs = pkgsFor system;
      zig = inputs.zig2nix.outputs.packages.${system}.zig-0_16_0;
      lock = lib.importJSON ./../build.zig.zon2json-lock;
    in
    pkgs.linkFarm "annai-dependencies" (
      lib.mapAttrsToList (zhash: dep: {
        name = "${zhash}.tar.gz";
        path =
          pkgs.runCommand "${dep.name}.tar.gz"
            {
              nativeBuildInputs = [ zig ];
              outputHash = dep.hash;
              outputHashMode = "flat";
            }
            ''
              touch "$TMPDIR/build.zig" # workaround <https://codeberg.org/ziglang/zig/issues/31866>
              hash="$(cd "$TMPDIR" && zig fetch --global-cache-dir "$TMPDIR" "${dep.url}")"
              mv "$TMPDIR/p/$hash.tar.gz" "$out"
            '';
      }) lock
    );

  # Only what the Zig build reads: editing the docs or the Nix files doesn't rebuild the binary.
  src = lib.fileset.toSource {
    root = ../.;
    fileset = lib.fileset.unions [
      ../build.zig
      ../build.zig.zon
      ../src
    ];
  };
in
{
  flake = {
    nixosModules = {
      annai = import ./module.nix self;
      # Resolver clients (ADR 0010): point a host at the uchi instance with the search domains.
      annai-resolver = import ./resolver-nixos.nix;
    };
    darwinModules.annai-resolver = import ./resolver-darwin.nix;
  };

  perSystem =
    { system, ... }:
    let
      pkgs = pkgsFor system;
    in
    {
      packages.annai = (envFor system).package {
        inherit src version;
        pname = "annai";
        zigTarget = zigTargets.${system};
        # A lock path that does not exist keeps zig2nix from running zon2nix; depsFor replaces it.
        zigBuildZonLock = "${src}/no-zon2nix";
        preBuild = ''
          ln -s ${depsFor system} "$ZIG_GLOBAL_CACHE_DIR"/p
        '';
        # `nix flake check` builds the package, so this runs `zig build test`.
        doCheck = true;
        zigCheckFlags = [ "test" ];
        meta = {
          description = "DNS server for a Nix-managed homelab";
          mainProgram = "annai";
        };
      };

      # Module evaluation runs on every system: the options of an example module are evaluated in
      # a NixOS configuration, rendered by nix/render.nix with this system's packages, and checked
      # by `annai check`; a configuration that does not match its mode must fail that build.
      checks = prefix (
        let
          pkgs = pkgsFor system;
          render =
            example: extra:
            let
              cfg =
                (lib.nixosSystem {
                  modules = [
                    self.nixosModules.annai
                    example
                    extra
                    { nixpkgs.hostPlatform = lib.replaceStrings [ "darwin" ] [ "linux" ] system; }
                  ];
                }).config.services.annai;
            in
            import ./render.nix {
              inherit pkgs cfg;
              package = self.packages.${system}.annai;
            };
        in
        {
          annai = self.packages.${system}.annai;
          module = render ./example.nix { };
          module-soto = render ./example-soto.nix { };
          module-metrics = render ./example.nix { services.annai.metrics.listen = "[::1]:9153"; };
          # `annai check` refuses a metrics listener off loopback, as the module's assertion does,
          # and says so in a schema v1 line (ADR 0011): a refused start writes the same to the journal.
          module-metrics-public =
            pkgs.runCommand "module-metrics-public"
              {
                failed = pkgs.testers.testBuildFailure (
                  render ./example.nix { services.annai.metrics.listen = "0.0.0.0:9153"; }
                );
              }
              ''
                grep -q '"event":"config-invalid"' $failed/testBuildFailure.log
                ${inputs.self.lib.nisshi.validateLogs.${system}} validate --logs < $failed/testBuildFailure.log
                touch $out
              '';
          module-metrics-assertion =
            let
              assertions =
                (lib.nixosSystem {
                  modules = [
                    self.nixosModules.annai
                    ./example.nix
                    {
                      services.annai.metrics.listen = "192.0.2.1:9153";
                      nixpkgs.hostPlatform = lib.replaceStrings [ "darwin" ] [ "linux" ] system;
                    }
                  ];
                }).config.assertions;
            in
            assert lib.any (a: !a.assertion) assertions;
            pkgs.writeText "module-metrics-assertion" "a non-loopback metrics listener fails the assertion";
          module-mode-mismatch = pkgs.testers.testBuildFailure (
            render ./example.nix {
              services.annai.mode = lib.mkForce "soto";
              services.annai.forwarding.upstreams = [ "192.0.2.53" ];
            }
          );
        }
        # The integration tests of ADR 0011 (VMs: Linux only).
        // lib.optionalAttrs (lib.hasSuffix "-linux" system) (
          let
            # nisshi's and masu's validators (ADR 0011): every test checks annai's real output.
            validate = {
              logs = inputs.self.lib.nisshi.validateLogs.${system};
              metrics = inputs.self.lib.masu.validateMetrics.${system};
            };
          in
          {
            authoritative = import ./test-authoritative.nix { inherit self pkgs validate; };
            forwarding = import ./test-forwarding.nix { inherit self pkgs validate; };
            update = import ./test-update.nix { inherit self pkgs validate; };
            reload = import ./test-reload.nix { inherit self pkgs validate; };
          }
        )
      );

      devShells.annai = (envFor system).mkShell { };

      # `nix run .#annai-fuzz -- <codec|respond|update|update-state|tcp|forward> <seconds> [seed]` from annai/
      # (ADR 0011): the seeded mutator of src/fuzz.zig in ReleaseSafe, so safety checks stay on.
      # Findings print as `fuzz: ...` lines; add each to src/corpus/fuzz.txt, which the tests replay.
      apps.annai-fuzz = {
        type = "app";
        program = lib.getExe (
          pkgs.writeShellApplication {
            name = "annai-fuzz";
            runtimeInputs = [ inputs.zig2nix.outputs.packages.${system}.zig-0_16_0 ];
            text = ''
              if [ "$#" -lt 2 ] || [ "$#" -gt 3 ]; then
                echo "usage: nix run .#annai-fuzz -- <codec|respond|update|update-state|tcp|forward> <seconds> [seed]" >&2
                exit 2
              fi
              exec zig build fuzz -Doptimize=ReleaseSafe -- "$@"
            '';
          }
        );
        meta.description = "Fuzz annai's codec, responder, UPDATE, TCP or forwarding path for a number of seconds";
      };
    };
}
