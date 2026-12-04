# Ported from the root flake's `modules-eval` check: the modules against stubs of the options
# they set and in NixOS systems, the darwin activation against a fake launchctl, the generated
# files checked by the binaries' `config check`.
{ pkgs, lib }:
let
  # Shared node settings for the module evaluations (keys: public test vectors).
  nodeSettings = {
    enable = true;
    privateKeyFile = "/run/secrets/kekkai-key";
    addresses = [
      "10.0.0.1/32"
      "fd00::1/128"
    ];
    peers.b = {
      publicKey = "3p7bfXt9wbTTW2HC7OQ1Nz+DQ8hbeGdNrfx+FG+IK08=";
      addresses = [ "10.0.0.2/32" ];
      endpoints = [ "b.example.org:4802" ];
      allowInbound = [
        "tcp/22"
        "udp/53"
      ];
    };
    lighthouses = [
      {
        publicKey = "ta5DN5JdcLfn//qzn1vkBX+LgBEF698PsB10l9cpxxo=";
        endpoint = "lighthouse.example.org:4800";
      }
    ];
    relays = [
      {
        publicKey = "HZekfj15ogjJcYSkT1dubjBB7Twk+3P6/n+fHFl14Ho=";
        endpoint = "relay.example.org:4801";
      }
    ];
    firewall.udpFlowsMax = 1024;
    metrics.listen = "127.0.0.1:9480";
    operators = [ "alice" ];
  };
  lighthouseSettings = {
    enable = true;
    privateKeyFile = "/run/secrets/kekkai-lighthouse-key";
    peers.a.publicKey = "hSDwCYkwp1R0i33ctD73Wg2/Og0mOBr066SpjqqbTmo=";
    peers.b.publicKey = "3p7bfXt9wbTTW2HC7OQ1Nz+DQ8hbeGdNrfx+FG+IK08=";
    metrics.listen = "127.0.0.1:9481";
    operators = [ "alice" ];
  };
  relaySettings = lighthouseSettings // {
    privateKeyFile = "/run/secrets/kekkai-relay-key";
    maxBytesPerSecond = 1000000;
    metrics.listen = "127.0.0.1:9482";
  };
  # The lighthouse or relay module against stubs of the NixOS options it sets, on this
  # system, so that the test can run `config check` on its file with this system's
  # binary.
  serviceFile =
    name: module: settings:
    let
      stub = lib.mkOption { type = lib.types.attrsOf lib.types.anything; };
    in
    (lib.evalModules {
      modules = [
        module
        {
          config._module.args.pkgs = pkgs;
          options = {
            environment.systemPackages = lib.mkOption { type = lib.types.listOf lib.types.package; };
            environment.etc = stub;
            users.users = stub;
            users.groups = stub;
            systemd.sockets = stub;
            systemd.services = stub;
          };
          config.services.${name} = settings;
        }
      ];
    }).config.services.${name}.configFile;
  lighthouseFile =
    serviceFile "kekkai-lighthouse" ../../nix/modules/lighthouse.nix
      lighthouseSettings;
  relayFile = serviceFile "kekkai-relay" ../../nix/modules/relay.nix relaySettings;
  # The darwin node module against stubs of the nix-darwin options it sets (0018: it is
  # tested by evaluation only); `modules-eval` runs `config check` on its node file.
  darwinWith =
    extra:
    let
      stub = lib.mkOption { type = lib.types.attrsOf lib.types.anything; };
    in
    (lib.evalModules {
      modules = [
        ../../nix/modules/darwin-node.nix
        {
          config._module.args.pkgs = pkgs;
          options = {
            environment.systemPackages = lib.mkOption { type = lib.types.listOf lib.types.package; };
            environment.etc = stub;
            users.knownGroups = lib.mkOption { type = lib.types.listOf lib.types.str; };
            users.groups = stub;
            launchd.daemons = stub;
            system.activationScripts = stub;
          };
          config.services.kekkai-node = nodeSettings;
        }
        extra
      ];
    }).config;
  darwinEval = darwinWith { };
  # `[pki]` (spec §4.2): CA 1 and a certificate of certificate.json (config check reads
  # neither the key nor the certificate's content, only their forms).
  pkiSettings = {
    caKeys = [ "HfIFGORPFjL1336cR3brPNDF2+QAhG4EtXQsTmN8jTE=" ];
    certificate = "AQAGbm9kZS1jAgAgta5DN5JdcLfn//qzn1vkBX+LgBEF698PsB10l9cpxxoDABD9dwAAAAAAAAAAAAAAAAADBQAIAAAAAGlVuQAGAAgAAAAAazbsgFcKAP73cdeveW3M8wFU0PlKbxlKSZcnsCeoyw90hYDw0uWXsNMx8WDtkI1Yezo5S6/oEW6f9XowT9Jg0Zs7Vgw=";
    prefixes = [
      "10.0.0.0/16"
      "fd77::/64"
    ];
  };
  pkiEval = darwinWith { services.kekkai-node.pki = pkiSettings; };
  # The NixOS node module, evaluated in a full NixOS system: the drvPath forces
  # every option and unit without building anything.
  nodeEval = import (pkgs.path + "/nixos/lib/eval-config.nix") {
    system = null;
    modules = [
      ../../nix/modules/node.nix
      {
        nixpkgs.pkgs = pkgs;
        boot.loader.grub.enable = false;
        fileSystems."/" = {
          device = "none";
          fsType = "tmpfs";
        };
        system.stateVersion = "26.05";
        users.users.alice.isNormalUser = true;
        services.kekkai-node = nodeSettings;
      }
    ];
  };
  # Same for the lighthouse and relay modules, with the node on the same host (0005).
  lighthouseEval = import (pkgs.path + "/nixos/lib/eval-config.nix") {
    system = null;
    modules = [
      ../../nix/modules/node.nix
      ../../nix/modules/lighthouse.nix
      ../../nix/modules/relay.nix
      {
        nixpkgs.pkgs = pkgs;
        boot.loader.grub.enable = false;
        fileSystems."/" = {
          device = "none";
          fsType = "tmpfs";
        };
        system.stateVersion = "26.05";
        users.users.alice.isNormalUser = true;
        services.kekkai-node = nodeSettings;
        services.kekkai-lighthouse = lighthouseSettings;
        services.kekkai-relay = relaySettings;
      }
    ];
  };
in
let
  daemon = darwinEval.launchd.daemons.kekkai-node.serviceConfig;
  # nix-darwin turns `command` into ProgramArguments behind `wait4path /nix/store`.
  command = darwinEval.launchd.daemons.kekkai-node.command;
  group = darwinEval.users.groups.kekkai;
in
assert
  lib.hasSuffix "exec ${lib.getExe pkgs.kekkai-node} --config /etc/kekkai/node.toml'" command
  && !(daemon ? ProgramArguments);
assert daemon.KeepAlive && daemon.RunAtLoad;
# 0026, spec §4.1: a peer change reloads, a restart-only section restarts.
assert
  let
    fingerprint = e: e.services.kekkai-node.restartFingerprint;
    file = e: "${e.services.kekkai-node.configFile}";
    peerChange = darwinWith {
      services.kekkai-node.peers.c = {
        publicKey = "ta5DN5JdcLfn//qzn1vkBX+LgBEF698PsB10l9cpxxo=";
        addresses = [ "10.0.0.9/32" ];
      };
    };
    portChange = darwinWith { services.kekkai-node.listenPort = 4803; };
    # Spec §4.1: `[pki]` values reload, its presence and `max_peers` restart.
    pkiWith = extra: darwinWith { services.kekkai-node.pki = pkiSettings // extra; };
    revokedChange = pkiWith { revoked = [ "key:3p7bfXt9wbTTW2HC7OQ1Nz+DQ8hbeGdNrfx+FG+IK08=" ]; };
    maxPeersChange = pkiWith { maxPeers = 8; };
  in
  fingerprint peerChange == fingerprint darwinEval
  && file peerChange != file darwinEval
  && fingerprint portChange != fingerprint darwinEval
  && fingerprint pkiEval != fingerprint darwinEval
  && fingerprint revokedChange == fingerprint pkiEval
  && file revokedChange != file pkiEval
  && fingerprint maxPeersChange != fingerprint pkiEval;
assert lib.hasInfix "/bin/launchctl kill SIGHUP system/org.nixos.kekkai-node"
  darwinEval.system.activationScripts.postActivation.text;
# R5: no failure is swallowed.
assert !lib.hasInfix "|| true" darwinEval.system.activationScripts.postActivation.text;
assert lib.all
  (
    unit:
    let
      service =
        nodeEval.config.systemd.services.${unit} or lighthouseEval.config.systemd.services.${unit};
    in
    lib.hasSuffix "/bin/kill -HUP $MAINPID" service.serviceConfig.ExecReload
    && builtins.length service.reloadTriggers == 1
    && builtins.length service.restartTriggers == 2
  )
  [
    "kekkai-node"
    "kekkai-lighthouse"
    "kekkai-relay"
  ];
assert group.members == [ "alice" ] && darwinEval.users.knownGroups == [ "kekkai" ];
let
  # The darwin activation fragment against a fake launchctl and markers in $TMPDIR,
  # under `set -e` like nix-darwin's activate script.
  activation =
    e:
    pkgs.writeText "kekkai-activation" (
      builtins.replaceStrings [ "/var/db/" "/bin/launchctl" ] [ "$MARKERS/" "launchctl" ]
        e.system.activationScripts.postActivation.text
    );
  peerChange = darwinWith {
    services.kekkai-node.peers.c = {
      publicKey = "ta5DN5JdcLfn//qzn1vkBX+LgBEF698PsB10l9cpxxo=";
      addresses = [ "10.0.0.9/32" ];
    };
  };
in
pkgs.runCommand "modules-eval" { } ''
  # R5, ADR 0026: markers move only after a successful launchctl action.
  export MARKERS=$TMPDIR/markers CALLS=$TMPDIR/calls
  mkdir -p $MARKERS bin
  printf '#!${pkgs.runtimeShell}\necho "$*" >> %s\n[ ! -e %s ]\n' $CALLS $TMPDIR/fail > bin/launchctl
  chmod +x bin/launchctl
  export PATH=$PWD/bin:$PATH
  run() { sh -ec ". $1"; }
  calls() { cat $CALLS 2>/dev/null | wc -l | tr -d ' '; }
  # First activation, launchctl refuses: the activation fails, no marker is written.
  touch $TMPDIR/fail
  ! run ${activation darwinEval}
  [ -z "$(ls $MARKERS)" ]
  rm $TMPDIR/fail
  # The retry restarts (no marker), then a second run does nothing.
  run ${activation darwinEval}
  grep -q '^kickstart -k system/org.nixos.kekkai-node$' $CALLS
  run ${activation darwinEval}
  [ "$(calls)" = 2 ]
  # A peer change signals; refused, the config marker stays and the retry signals again.
  touch $TMPDIR/fail
  ! run ${activation peerChange}
  rm $TMPDIR/fail
  run ${activation peerChange}
  [ "$(tail -n 1 $CALLS)" = "kill SIGHUP system/org.nixos.kekkai-node" ]
  [ "$(calls)" = 4 ]
  run ${activation peerChange}
  [ "$(calls)" = 4 ]
  # Interrupted after the kickstart, before the markers: the next run restarts again.
  rm $MARKERS/kekkai-node.restart
  run ${activation darwinEval}
  [ "$(tail -n 1 $CALLS)" = "kickstart -k system/org.nixos.kekkai-node" ]
  # v0.6 finding 2: at boot the launchd job waits for the key file instead of starting
  # the node, which would exit on the missing file; it starts the node once it exists.
  printf '#!${pkgs.runtimeShell}\necho "$*" > %s\n' $TMPDIR/started > bin/kekkai-node
  chmod +x bin/kekkai-node
  sh -c ${
    lib.escapeShellArg (
      builtins.replaceStrings
        [ (lib.getExe pkgs.kekkai-node) darwinEval.services.kekkai-node.privateKeyFile ]
        [ "kekkai-node" "$TMPDIR/key" ]
        darwinEval.launchd.daemons.kekkai-node.command
    )
  } &
  sleep 3
  [ ! -e $TMPDIR/started ]
  touch $TMPDIR/key
  # Started by the key (polled every second), not by the 60 s fallback.
  sleep 3
  [ -e $TMPDIR/started ]
  wait $!
  [ "$(cat $TMPDIR/started)" = "--config /etc/kekkai/node.toml" ]
  ${lib.getExe pkgs.kekkai-node} config check --config ${
    darwinEval.environment.etc."kekkai/node.toml".source
  }
  grep -q 'allow_inbound = \["tcp/22", "udp/53"\]' ${darwinEval.services.kekkai-node.configFile}
  ! grep -q '^\[pki\]' ${darwinEval.services.kekkai-node.configFile}
  ${lib.getExe pkgs.kekkai-node} config check --config ${pkiEval.services.kekkai-node.configFile}
  grep -q '^prefixes = \["10.0.0.0/16", "fd77::/64"\]' ${pkiEval.services.kekkai-node.configFile}
  ! grep -q 'max_peers' ${pkiEval.services.kekkai-node.configFile}
  grep -q 'udp_flows_max = 1024' ${darwinEval.services.kekkai-node.configFile}
  grep -q 'listen = "127.0.0.1:9480"' ${darwinEval.services.kekkai-node.configFile}
  grep -q 'endpoint = "lighthouse.example.org:4800"' ${darwinEval.services.kekkai-node.configFile}
  grep -q 'endpoint = "relay.example.org:4801"' ${darwinEval.services.kekkai-node.configFile}
  ${lib.getExe pkgs.kekkai-lighthouse} config check --config ${lighthouseFile}
  ${lib.getExe pkgs.kekkai-relay} config check --config ${relayFile}
  grep -q 'max_bytes_per_second = 1000000' ${relayFile}
  echo ${builtins.unsafeDiscardStringContext nodeEval.config.system.build.toplevel.drvPath} \
       ${builtins.unsafeDiscardStringContext lighthouseEval.config.system.build.toplevel.drvPath} \
       ${lib.concatMapStrings (p: p.name) darwinEval.environment.systemPackages} > $out
''
