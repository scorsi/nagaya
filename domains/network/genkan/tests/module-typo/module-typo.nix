# Ported from the root flake's `genkan-module-typo` check: `log.levle` is not a key of the TOML,
# so `genkan validate` refuses the configuration and its build fails. The test passes when that
# build fails, and fails when the typo is removed and the configuration is accepted.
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
        services.genkan.settings.log.levle = "info";
      }
    ];
  };
in
pkgs.testers.testBuildFailure nixos.config.environment.etc."genkan/genkan.toml".source
