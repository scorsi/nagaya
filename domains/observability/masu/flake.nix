{
  description = "masu (枡) — metric store: raw scrape archive and the metric convention";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-26.05-darwin";

    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };

    treefmt-nix = {
      url = "github:numtide/treefmt-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    crane.url = "github:ipetkov/crane";
  };

  outputs =
    inputs@{ self, ... }:
    inputs.flake-parts.lib.mkFlake { inherit inputs; } (
      { lib, config, ... }:
      {
        systems = [
          "aarch64-darwin"
          "aarch64-linux"
          "x86_64-linux"
        ];

        imports = [ inputs.treefmt-nix.flakeModule ];

        flake = {
          overlays.default = final: _prev: {
            masu = final.callPackage ./nix/package.nix { craneLib = inputs.crane.mkLib final; };
          };

          # The full `services.masu` of milestone M1 (nix/modules/module.nix).
          nixosModules.default =
            { pkgs, ... }:
            {
              imports = [ ./nix/modules/module.nix ];
              # Usable without the overlay.
              services.masu.package = lib.mkDefault self.packages.${pkgs.stdenv.hostPlatform.system}.masu;
            };

          lib = {
            # Path of the `masu` binary, per system, for other repositories' tests:
            # `${masu.lib.validateMetrics.${system}} validate --metrics http://127.0.0.1:<port>/metrics`.
            validateMetrics = lib.genAttrs config.systems (system: lib.getExe self.packages.${system}.masu);
            # The published rules (ADR 0009): records/records.ndjson, metrics/{valid,invalid}.
            fixtures = ./fixtures;
            # The wire protos, for the repositories that compile them (hikyaku).
            proto = ./proto;
          };
        };

        perSystem =
          {
            pkgs,
            system,
            ...
          }:
          {
            _module.args.pkgs = import inputs.nixpkgs {
              inherit system;
              overlays = [ self.overlays.default ];
            };

            packages = {
              inherit (pkgs) masu;
              default = pkgs.masu;
            };

            devShells.default = pkgs.mkShellNoCC {
              packages = with pkgs; [
                cargo
                openssl
                rustc
                rust-analyzer
                clippy
                rustfmt
                buf
                protobuf
              ];
            };

            # Checked by dandori's targets (crates, nix tests, system tests), not by flake checks.
            treefmt = {
              flakeCheck = false;
              projectRootFile = "flake.nix";
              # masu alone, not `self`: the whole repository, so the check would follow every commit.
              projectRoot = ./.;
              programs = {
                rustfmt.enable = true;
                nixfmt.enable = true;
              };
              settings.excludes = [
                "target/**"
                "Cargo.lock"
                "fixtures/**"
              ];
            };
          };
      }
    );
}
