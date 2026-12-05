{
  description = "nagaya (長屋) — the homelab's monorepo: every product, and the platform which deploys them";

  # One lock for the whole repository: every external input is declared here once. Inputs can't be
  # computed, hence the repetition below.
  inputs = {
    # One nixpkgs for the whole repo: the -darwin branch has an up-to-date macOS binary cache.
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-26.05-darwin";
    nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };
    treefmt-nix = {
      url = "github:numtide/treefmt-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    crane.url = "github:ipetkov/crane";
    zig2nix = {
      url = "github:Cloudef/zig2nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    import-tree.url = "github:vic/import-tree";
    nix-darwin = {
      url = "github:nix-darwin/nix-darwin/nix-darwin-26.05";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    home-manager = {
      url = "github:nix-community/home-manager/release-26.05";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nix-homebrew.url = "github:zhaofengli/nix-homebrew";
    catppuccin = {
      url = "github:catppuccin/nix/release-26.05";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    stylix = {
      url = "github:nix-community/stylix/release-26.05";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    preservation.url = "github:nix-community/preservation";
    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };

  };

  # One flake (ADR 0003): every output comes from a module imported below, one per product
  # (`<p>/nix/flake-module.nix`, under domains/, libraries/ or tooling/), then the platform (the
  # configuration of every machine, ADR 0002), which sets `systems`. A product reaches another
  # through `inputs.self`.
  outputs =
    inputs:
    inputs.flake-parts.lib.mkFlake { inherit inputs; } (
      { lib, ... }:
      {
        # private/ directories (git-crypt encrypted) are skipped: their values are read only when
        # used (platform/shared/private.nix).
        imports = [
          inputs.flake-parts.flakeModules.modules
          ./domains/forge/kajiba/nix/flake-module.nix
          ./domains/forge/koseki/nix/flake-module.nix
          ./domains/forge/oroshi/nix/flake-module.nix
          ./domains/network/annai/nix/flake-module.nix
          ./domains/network/genkan/nix/flake-module.nix
          ./domains/network/hanko/nix/flake-module.nix
          ./domains/network/kekkai/nix/flake-module.nix
          ./domains/observability/hikyaku/nix/flake-module.nix
          ./domains/observability/masu/nix/flake-module.nix
          ./domains/observability/nisshi/nix/flake-module.nix
          ./domains/observability/yagura/nix/flake-module.nix
          ./domains/personal/rirekisho/nix/flake-module.nix
          ./domains/storage/azukari/nix/flake-module.nix
          ./libraries/nuri/nix/flake-module.nix
          ./tooling/dandori/nix/flake-module.nix
          ./tooling/kanna/nix/flake-module.nix
          ./tooling/shiori/nix/flake-module.nix
          (inputs.import-tree.filterNot (lib.hasInfix "/private/") [
            ./machines
            ./platform/features
            ./platform/flake
            ./platform/shared
          ])
        ];
        # flake-parts declares `flake.nixosModules` but not `flake.darwinModules`: declared here,
        # the same way, so that the products' modules merge into it.
        options.flake.darwinModules = lib.mkOption {
          type = lib.types.lazyAttrsOf lib.types.deferredModule;
          default = { };
          apply = lib.mapAttrs (
            name: module: {
              _class = "darwin";
              _file = "flake.darwinModules.${name}";
              imports = [ module ];
            }
          );
          description = "nix-darwin modules.";
        };

        # The same for `flake.homeModules`.
        options.flake.homeModules = lib.mkOption {
          type = lib.types.lazyAttrsOf lib.types.deferredModule;
          default = { };
          apply = lib.mapAttrs (
            name: module: {
              _class = "homeManager";
              _file = "flake.homeModules.${name}";
              imports = [ module ];
            }
          );
          description = "home-manager modules.";
        };

        # The same for `flake.lib`: what a product exposes to the others (validators, protos, fixtures).
        options.flake.lib = lib.mkOption {
          type = lib.types.lazyAttrsOf lib.types.anything;
          default = { };
          description = "Libraries and files a product shares with the others, by product.";
        };
      }
    );
}
