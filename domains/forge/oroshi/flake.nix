{
  description = "oroshi (卸) — package registry";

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

    # Unused since the system tests moved to dandori; kept until the root flake stops following
    # them.
    nisshi = {
      url = "path:../nisshi";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-parts.follows = "flake-parts";
      inputs.treefmt-nix.follows = "treefmt-nix";
    };
    masu = {
      url = "path:../masu";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-parts.follows = "flake-parts";
      inputs.treefmt-nix.follows = "treefmt-nix";
      inputs.crane.follows = "crane";
    };
  };

  outputs =
    inputs:
    inputs.flake-parts.lib.mkFlake { inherit inputs; } {
      systems = [
        "aarch64-darwin"
        "aarch64-linux"
        "x86_64-linux"
      ];

      imports = [ inputs.treefmt-nix.flakeModule ];

      flake.nixosModules.default = import ./nix/module.nix inputs.self;

      perSystem =
        { pkgs, ... }:
        let
          craneLib = inputs.crane.mkLib pkgs;
          oroshi-server = pkgs.callPackage ./nix/package.nix { inherit craneLib; };
        in
        {
          packages = {
            inherit oroshi-server;
            default = oroshi-server;
          };

          devShells.default = pkgs.mkShell {
            packages = with pkgs; [
              cargo
              rustc
              rust-analyzer
              clippy
              rustfmt
              sqlite
              nix
            ];
          };

          # The checks are dandori targets (BUILD files, system-tests/).
          treefmt = {
            flakeCheck = false;
            projectRootFile = "flake.nix";
            # oroshi alone, not `self`: the whole repository, so the check would follow every commit.
            projectRoot = ./.;
            programs = {
              rustfmt.enable = true;
              nixfmt.enable = true;
            };
            settings.excludes = [
              "target/**"
              "result*"
              "Cargo.lock"
            ];
          };
        };
    };
}
