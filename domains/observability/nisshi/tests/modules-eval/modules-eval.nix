# The module evaluates in a NixOS system: its package installed, a notify service.
{ pkgs, lib }:
let
  # The flake's package holds both binaries; dandori builds one target per crate.
  package = pkgs.symlinkJoin {
    name = "nisshi";
    paths = [
      pkgs.nisshi
      pkgs.nisshi-store
    ];
  };
  nixos = import (pkgs.path + "/nixos/lib/eval-config.nix") {
    system = null;
    modules = [
      (import ../../nix/modules/module.nix {
        packages.${pkgs.stdenv.hostPlatform.system}.nisshi = package;
      })
      {
        nixpkgs.pkgs = pkgs;
        boot.loader.grub.enable = false;
        fileSystems."/" = {
          device = "none";
          fsType = "tmpfs";
        };
        system.stateVersion = "26.05";
        services.nisshi = {
          enable = true;
          listen = [ "[::1]:9473" ];
          tls = {
            certFile = "/var/lib/hanko/nisshi/fullchain.pem";
            keyFile = "/var/lib/hanko/nisshi/key.pem";
          };
          tokens.${builtins.hashString "sha256" "example"} = "node:node-a";
          retentionDays = null;
        };
      }
    ];
  };
in
assert lib.any (p: lib.getName p == "nisshi") nixos.config.environment.systemPackages;
assert nixos.config.systemd.services.nisshi.serviceConfig.Type == "notify";
pkgs.writeText "nisshi-module-eval" (
  builtins.unsafeDiscardStringContext nixos.config.system.build.toplevel.drvPath
)
