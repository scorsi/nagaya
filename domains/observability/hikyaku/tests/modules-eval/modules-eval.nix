# Both modules evaluate; the rendered TOML passes `hikyaku check` and carries the options (ADR
# 0007). Ported from the root flake's `modules-eval` check: the modules get the dep's package
# instead of the flake's `self`.
{ pkgs, lib }:
let
  self.packages.${pkgs.stdenv.hostPlatform.system}.hikyaku = pkgs.hikyaku;
  # Module settings shared by the evaluations below (ADR 0007's example).
  settings = {
    enable = true;
    node = "node-a";
    spoolLimit = 1073741824;
    targets.annai.url = "http://127.0.0.1:9153/metrics";
    targets.node = {
      url = "http://127.0.0.1:9100/metrics";
      maxSeries = 10000;
    };
    masu = {
      url = "https://192.0.2.10:9472";
      serverName = "masu.internal";
      caFile = "/run/secrets/observability-ca";
      tokenFile = "/run/secrets/hikyaku-token";
    };
  };
  # The darwin module against stubs of the nix-darwin options it sets (kekkai's pattern).
  darwinEvalWith =
    extra:
    let
      stub = lib.mkOption { type = lib.types.attrsOf lib.types.anything; };
    in
    (lib.evalModules {
      modules = [
        (import ../../nix/modules/darwin.nix self)
        {
          config._module.args.pkgs = pkgs;
          options = {
            environment.systemPackages = lib.mkOption { type = lib.types.listOf lib.types.package; };
            launchd.daemons = stub;
            system.activationScripts = stub;
          };
          config.services.hikyaku =
            settings
            // {
              files.kekkai-node.path = "/var/log/kekkai-node.log";
            }
            // extra;
        }
      ];
    }).config;
  darwinEval = darwinEvalWith { };
  # A dedicated account instead of root (ADR 0007, amended 2026-10-22).
  darwinEvalUser = darwinEvalWith {
    user = "_hikyaku";
    group = "_hikyaku";
  };
  # The NixOS module in a full system: the
  # drvPath forces every option and unit without building anything.
  nixosEval = import (pkgs.path + "/nixos/lib/eval-config.nix") {
    system = null;
    modules = [
      (import ../../nix/modules/nixos.nix self)
      {
        nixpkgs.pkgs = pkgs;
        boot.loader.grub.enable = false;
        fileSystems."/" = {
          device = "none";
          fsType = "tmpfs";
        };
        system.stateVersion = "26.05";
        services.hikyaku = settings;
      }
    ];
  };
in
let
  daemon = darwinEval.launchd.daemons.hikyaku.serviceConfig;
  # nix-darwin turns `command` into ProgramArguments behind `wait4path /nix/store`.
  command = darwinEval.launchd.daemons.hikyaku.command;
  unit = nixosEval.config.systemd.services.hikyaku.serviceConfig;
  userDaemon = darwinEvalUser.launchd.daemons.hikyaku.serviceConfig;
  activation = darwinEval.system.activationScripts.postActivation.text;
  userActivation = darwinEvalUser.system.activationScripts.postActivation.text;
in
assert daemon.KeepAlive && daemon.RunAtLoad;
assert !(daemon ? UserName) && !(daemon ? GroupName);
assert lib.hasInfix "chown -R root:wheel /var/lib/hikyaku" activation;
assert userDaemon.UserName == "_hikyaku" && userDaemon.GroupName == "_hikyaku";
assert lib.hasInfix "chown -R _hikyaku:_hikyaku /var/lib/hikyaku" userActivation;
assert lib.hasInfix "chmod 700 /var/lib/hikyaku" userActivation;
assert
  command == "${lib.getExe pkgs.hikyaku} run ${darwinEval.services.hikyaku.configFile}"
  && !(daemon ? ProgramArguments);
assert unit.MemoryMax == "64M" && unit.Type == "notify" && unit.Restart == "always";
assert lib.elem "systemd-journal-flush.service" nixosEval.config.systemd.services.hikyaku.after;
assert
  unit.LoadCredential == [
    "masu-token:/run/secrets/hikyaku-token"
    "masu-ca:/run/secrets/observability-ca"
  ];
pkgs.runCommand "hikyaku-modules-eval" { } ''
  toml=${darwinEval.services.hikyaku.configFile}
  grep -q '^journald = false' $toml
  grep -q '^max_series = 10000' $toml
  grep -q '^\[files.kekkai-node\]' $toml
  grep -q '^token_file = "/run/secrets/hikyaku-token"' $toml
  grep -q '^server_name = "masu.internal"' $toml
  ! grep -q nisshi $toml
  echo ${builtins.unsafeDiscardStringContext nixosEval.config.system.build.toplevel.drvPath} > $out
''
