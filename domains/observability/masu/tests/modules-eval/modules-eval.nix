# Ported from the root flake's `module-eval`, `module-client` and `module-query` checks: each
# system's toplevel drvPath forces every option and unit without building.
{ pkgs, lib }:
let
  moduleEval = import (pkgs.path + "/nixos/lib/eval-config.nix") {
    system = null;
    modules = [
      ../../nix/modules/module.nix
      {
        nixpkgs.pkgs = pkgs;
        boot.loader.grub.enable = false;
        fileSystems."/" = {
          device = "none";
          fsType = "tmpfs";
        };
        system.stateVersion = "26.05";
        services.masu = {
          enable = true;
          listen = [ "[::]:9472" ];
          tls.certFile = "/var/lib/hanko/masu/fullchain.pem";
          tls.keyFile = "/var/lib/hanko/masu/key.pem";
          tokens."a3f1c2d4e5b6a7f8091a2b3c4d5e6f708192a3b4c5d6e7f8091a2b3c4d5e6f70" = "node:node-a";
          retentionDays = null;
        };
      }
    ];
  };
  clientModuleEval = moduleEval.extendModules {
    modules = [
      {
        services.masu.enable = lib.mkForce false;
        programs.masu = {
          enable = true;
          queryUrl = "https://metrics.example.test:9474";
          tokenFile = "/run/secrets/masu-reader";
          caFile = "/run/certs/ca.pem";
        };
      }
    ];
  };
  queryModuleEval = moduleEval.extendModules {
    modules = [
      {
        services.masu.enable = lib.mkForce false;
        services.masu.query = {
          enable = true;
          listen = [ "127.0.0.1:9474" ];
          tls.certFile = "/run/certs/query.pem";
          tls.keyFile = "/run/secrets/query-key";
        };
      }
    ];
  };
  service = queryModuleEval.config.systemd.services.masu-query.serviceConfig;
  drv = e: builtins.unsafeDiscardStringContext e.config.system.build.toplevel.drvPath;
in
# The metrics listener is off unless the deployment sets a port.
assert moduleEval.config.services.masu.metrics.listen == null;
assert !(clientModuleEval.config.systemd.services ? masu);
assert !(clientModuleEval.config.systemd.services ? masu-query);
assert !(clientModuleEval.config.users.users ? masu);
assert clientModuleEval.config.environment.variables.MASU_TOKEN_FILE == "/run/secrets/masu-reader";
assert !(queryModuleEval.config.systemd.services ? masu);
assert service.ReadOnlyPaths == [ "/var/lib/masu" ];
assert !(service ? StateDirectory);
assert !(service ? ReadWritePaths);
assert service.MemoryMax == "512M";
pkgs.writeText "modules-eval" (
  lib.concatMapStringsSep "\n" drv [
    moduleEval
    clientModuleEval
    queryModuleEval
  ]
)
