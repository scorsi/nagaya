# hanko's outputs in the root flake (nagaya ADR 0003). annai and nisshi are still sub-flakes, read
# through `inputs` by the nixosTests.
{ inputs, lib, ... }:
let
  self = inputs.self;
  pkgsFor = system: inputs.nixpkgs.legacyPackages.${system};

  # Only what the Go build reads: editing the docs or the Nix files doesn't rebuild the binary.
  src = lib.fileset.toSource {
    root = ../.;
    fileset = lib.fileset.unions [
      ../go.mod
      ../go.sum
      ../testdata
      (lib.fileset.fileFilter (f: f.hasExt "go") ../.)
    ];
  };

  # The example module configuration on a Linux host, whatever system evaluates it.
  nixosFor =
    linux: extra:
    lib.nixosSystem {
      modules = [
        self.nixosModules.hanko
        self.nixosModules.hanko-ca
        ./example.nix
        extra
        { nixpkgs.hostPlatform = linux; }
      ];
    };
in
{
  flake.nixosModules = {
    hanko = import ./module.nix self;
    hanko-ca = import ./ca.nix self;
  };

  perSystem =
    { system, ... }:
    let
      pkgs = pkgsFor system;
      # One build holds every binary (ADR 0014); hanko-node and hanko-ca only change what
      # `lib.getExe` returns.
      hanko = pkgs.callPackage ./package.nix { inherit src; };
      # The example module configuration on a Linux host, whatever system evaluates it.
      linux = if lib.hasSuffix "-linux" system then system else "aarch64-linux";
      moduleConfig = extra: (nixosFor system extra).config.environment.etc."hanko/hanko.toml".source;
      evaluated = (nixosFor linux { }).config;
      ca = evaluated.systemd.services.hanko-ca.serviceConfig;
    in
    {
      packages = {
        inherit hanko;
        # Same derivation; `//` changes only the attribute set, not the build.
        hanko-node = hanko // {
          meta = hanko.meta // {
            mainProgram = "hanko-node";
          };
        };
        hanko-ca = hanko // {
          meta = hanko.meta // {
            mainProgram = "hanko-ca";
          };
        };
      };
      checks = {
        hanko = self.packages.${system}.hanko;

        # Forces the configuration at eval time; the store paths are dropped so nothing is built.
        hanko-module-eval =
          assert lib.all
            (
              unit:
              unit.UMask == "0077"
              && unit.LimitCORE == 0
              && unit.CoredumpFilter == "0x0"
              && unit.ProtectKernelTunables
              && unit.ProtectKernelModules
              && unit.ProtectKernelLogs
              && unit.ProtectControlGroups
              && unit.ProtectClock
              && unit.RestrictNamespaces
              && unit.RestrictRealtime
              && unit.RestrictSUIDSGID
              && unit.LockPersonality
              && unit.SystemCallArchitectures == "native"
              && unit.CapabilityBoundingSet == ""
              && unit.NoNewPrivileges
              && unit.ProtectSystem == "strict"
              && unit.ProtectHome
              && unit.PrivateTmp
              && unit.PrivateDevices
              &&
                unit.RestrictAddressFamilies == [
                  "AF_INET"
                  "AF_INET6"
                  "AF_UNIX"
                ]
              && !(unit ? DynamicUser)
            )
            [
              evaluated.systemd.services.hanko-node.serviceConfig
              evaluated.systemd.services.hanko-node-renew.serviceConfig
              evaluated.systemd.services.hanko-ca.serviceConfig
            ];
          assert lib.all (unit: unit.TimeoutStartSec > 660) [
            evaluated.systemd.services.hanko-node.serviceConfig
            evaluated.systemd.services.hanko-node-renew.serviceConfig
          ];
          # A failed boot or switch run is retried, bounded; the timer's twin is not (ADR 0001).
          assert
            evaluated.systemd.services.hanko-node.serviceConfig.Restart == "on-failure"
            && evaluated.systemd.services.hanko-node.serviceConfig.RestartSec == "30s"
            # Exit 10, cmd/hanko-node's exitNoQuickRetry, waits for the timer.
            && evaluated.systemd.services.hanko-node.serviceConfig.RestartPreventExitStatus == "10"
            && evaluated.systemd.services.hanko-node.startLimitIntervalSec == 3600
            && evaluated.systemd.services.hanko-node.startLimitBurst == 5
            && !(evaluated.systemd.services.hanko-node-renew.serviceConfig ? Restart);
          # The node runs as user hanko on the same state directory whatever its name (ADR 0014).
          assert
            lib.hasSuffix "/bin/hanko-node run /etc/hanko/hanko.toml" evaluated.systemd.services.hanko-node.serviceConfig.ExecStart
            && evaluated.systemd.services.hanko-node.serviceConfig.User == "hanko"
            && evaluated.systemd.services.hanko-node.serviceConfig.StateDirectory == "hanko"
            && evaluated.systemd.timers.hanko-node.timerConfig.Unit == "hanko-node-renew.service";
          # hanko-ca: its own static user, persists nothing (ADR 0004, ADR 0005).
          assert
            ca.User == "hanko-ca"
            && evaluated.users.users.hanko-ca.isSystemUser
            && !(ca ? StateDirectory)
            && lib.hasSuffix "/bin/hanko-ca serve /etc/hanko/ca.toml" ca.ExecStart;
          assert lib.all (c: c.group != "") evaluated.services.hanko-node.settings.certificates;
          # The internal issuer's table and keys reach the file (ADR 0002, ADR 0004).
          assert
            evaluated.services.hanko-node.settings.internal.ca == "[fd12:3456:789a::1]:4900"
            && evaluated.services.hanko-node.settings.internal.renew_fraction == 0.25
            && lib.any (
              c: c.issuer == "internal" && c.spiffe_id == "spiffe://uchi.example.org/vm/api" && !(c ? hosts)
            ) evaluated.services.hanko-node.settings.certificates;
          pkgs.runCommand "hanko-module-eval" { } ''
            echo ${
              lib.escapeShellArg (
                builtins.unsafeDiscardStringContext (
                  builtins.toJSON {
                    inherit (evaluated.systemd) tmpfiles;
                    unit = evaluated.systemd.services.hanko-node.serviceConfig;
                    renew = evaluated.systemd.services.hanko-node-renew.serviceConfig;
                    inherit ca;
                    timer = evaluated.systemd.timers.hanko-node.timerConfig;
                    polkit = evaluated.security.polkit.extraConfig;
                    config = evaluated.environment.etc."hanko/hanko.toml".source.name;
                    caConfig = evaluated.environment.etc."hanko/ca.toml".source.name;
                  }
                )
              )
            } > $out
          '';

        hanko-buf-lint = pkgs.runCommand "hanko-buf-lint" { nativeBuildInputs = [ pkgs.buf ]; } ''
          export HOME=$TMPDIR
          cd ${../proto}
          buf lint
          touch $out
        '';

        hanko-proto-generated =
          pkgs.runCommand "hanko-proto-generated"
            {
              nativeBuildInputs = [
                pkgs.buf
                pkgs.protoc-gen-go
                pkgs.protoc-gen-go-grpc
              ];
            }
            ''
              export HOME=$TMPDIR
              cp -r ${../proto} proto
              cp ${../buf.gen.yaml} buf.gen.yaml
              buf generate proto
              diff -r ${../internal/gen} internal/gen
              touch $out
            '';
      }
      // lib.optionalAttrs (lib.hasSuffix "-linux" system) {
        hanko-module = moduleConfig { };
        hanko-ca-module = (nixosFor system { }).config.environment.etc."hanko/ca.toml".source;
        hanko-module-typo = pkgs.testers.testBuildFailure (moduleConfig {
          services.hanko-node.settings.dns.nmaeservers = [ "203.0.113.10:53" ];
        });
        hanko-acme = import ./test-acme.nix {
          inherit self pkgs;
          # nisshi's `lib`, from the root flake now.
          nisshi = inputs.self.lib.nisshi;
        };
        hanko-internal = import ./test-internal.nix {
          inherit self pkgs;
          # nisshi's `lib`, from the root flake now.
          nisshi = inputs.self.lib.nisshi;
        };
      };
      devShells.hanko = pkgs.mkShellNoCC {
        packages = with pkgs; [
          go
          gopls
          buf
          protoc-gen-go
          protoc-gen-go-grpc
        ];
      };
    };
}
