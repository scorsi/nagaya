# Ported from the root flake's `genkan-module` check: the sample configuration of
# nix/example.nix builds, and `genkan validate` accepts the TOML it generates.
{ pkgs, lib }:
let
  nixos = import (pkgs.path + "/nixos/lib/eval-config.nix") {
    system = null;
    modules = [
      (import ../../nix/module.nix {
        packages.${pkgs.stdenv.hostPlatform.system}.genkan = pkgs.genkan-server;
      })
      ../../nix/example.nix
      {
        nixpkgs.pkgs = pkgs;
        boot.loader.grub.enable = false;
        fileSystems."/" = {
          device = "none";
          fsType = "tmpfs";
        };
      }
    ];
  };
in
nixos.config.environment.etc."genkan/genkan.toml".source
