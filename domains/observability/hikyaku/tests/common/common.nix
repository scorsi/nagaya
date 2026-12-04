# Shared by hikyaku's system tests (dandori ADR 0007), ported from nix/tests/common.nix: the
# agent's machine with the line generator (gen.nu), and for M2 the store machine (masu and nisshi
# through their own modules), a test CA and the tokens. Test-only values, no deployment data.
# pkgs holds the deps' crates (system_test.bzl). The test network numbers machines by name:
# `machine` is 192.168.1.1, `store` 192.168.1.2.
{ pkgs, lib }:
rec {
  gen = pkgs.writeShellScriptBin "gen" ''
    exec ${lib.getExe pkgs.nushell} ${./gen.nu} "$@"
  '';

  # A test CA and a leaf for the stores' TLS name, and another self-signed certificate a
  # `ca_file` can be pinned to by mistake.
  certs = pkgs.runCommand "hikyaku-test-certs" { nativeBuildInputs = [ pkgs.openssl ]; } ''
    mkdir $out && cd $out
    openssl req -x509 -newkey rsa:2048 -nodes -days 3650 -subj /CN=hikyaku-test-ca \
      -keyout ca.key -out ca.pem
    openssl req -newkey rsa:2048 -nodes -subj /CN=store.example.org -keyout leaf.key -out leaf.csr
    openssl x509 -req -in leaf.csr -CA ca.pem -CAkey ca.key -CAcreateserial -days 3650 \
      -extfile <(printf 'subjectAltName=DNS:store.example.org,IP:127.0.0.1') -out leaf.pem
    openssl req -x509 -newkey rsa:2048 -nodes -days 3650 -subj /CN=other \
      -keyout other.key -out other.pem
  '';
  # Also in common.lua.
  tokens = {
    nodeA = "test-token-node-a";
    nodeB = "test-token-node-b";
    reader = "test-token-reader";
    unknown = "test-token-unknown";
  };
  tokenFile = name: "${pkgs.writeText "token-${name}" tokens.${name}}";
  sha256 = builtins.hashString "sha256";
  mib = 1024 * 1024;
  storeAddress = "192.168.1.2";

  # The agent, no destinations (M1), and the tools the scripts use.
  machine =
    {
      spoolLimit ? 1073741824,
    }:
    {
      imports = [
        (import ../../nix/modules/nixos.nix {
          packages.${pkgs.stdenv.hostPlatform.system}.hikyaku = pkgs.hikyaku;
        })
      ];
      environment.systemPackages = [
        gen
        pkgs.jq
        pkgs.zstd
        pkgs.curl
        # The log and metric validators (nisshi's and masu's rules, ADR 0008).
        pkgs.nisshi
        pkgs.masu
      ];
      services.hikyaku = {
        enable = true;
        inherit spoolLimit;
      };
      # VM backend: the test instrumentation forwards every journal entry to the serial console,
      # synchronously, and journald then lags the generators by minutes; notice and above stay
      # visible. No default rate limit: a generator must reach the journal whole.
      # A unit's LogRateLimitIntervalSec=0 means "journald's default", not "off": with the
      # global limit off, journald-suppressed restores the defaults in its node.
      environment.etc."systemd/journald.conf.d/rate-limit-off.conf".text = ''
        [Journal]
        MaxLevelConsole=notice
        RateLimitIntervalSec=0
      '';
    };

  # M2: masu and nisshi through their own modules (TLS, tokens as hashes, metrics listeners set
  # explicitly: their default is off). masu 9472, nisshi 9473 on every address; their /metrics
  # on loopback 9475 and 9474.
  store = {
    imports = [
      ../../../masu/nix/modules/module.nix
      (import ../../../nisshi/nix/modules/module.nix {
        # The modules expect one package with every binary; dandori builds one per crate.
        packages.${pkgs.stdenv.hostPlatform.system}.nisshi = pkgs.symlinkJoin {
          name = "nisshi";
          paths = [
            pkgs.nisshi
            pkgs.nisshi-store
          ];
        };
      })
    ];
    services =
      let
        common = {
          enable = true;
          tls = {
            certFile = "${certs}/leaf.pem";
            keyFile = "${certs}/leaf.key";
          };
          tokens = {
            ${sha256 tokens.nodeA} = "node:node-a";
            ${sha256 tokens.nodeB} = "node:node-b";
            ${sha256 tokens.reader} = "reader";
          };
          # The test machine's disk is small: the stores' 2 GiB default reserve would answer
          # 507 forever.
          diskReserve = 8 * mib;
        };
      in
      {
        masu = common // {
          package = pkgs.symlinkJoin {
            name = "masu";
            paths = [
              pkgs.masu
              pkgs.masu-store
            ];
          };
          listen = [ "0.0.0.0:9472" ];
          metrics.listen = "127.0.0.1:9475";
        };
        nisshi = common // {
          listen = [ "0.0.0.0:9473" ];
          metrics.listen = "127.0.0.1:9474";
        };
      };
    # Test node only: the scenarios stop and start the stores more than StartLimitBurst allows.
    systemd.services.masu.startLimitIntervalSec = 0;
    systemd.services.nisshi.startLimitIntervalSec = 0;
    networking.firewall.allowedTCPPorts = [
      9472
      9473
    ];
    environment.systemPackages = [
      pkgs.zstd
      pkgs.jq
      pkgs.curl
    ];
  };

  # M2: the agent with both destinations on the store machine: an IP literal and `server_name`
  # (ADR 0005, 0006), the pinned test CA, the node's token; the agent scrapes its own /metrics
  # every second (ADR 0008's time scaling).
  agent =
    {
      spoolLimit ? 1073741824,
      token ? "nodeA",
      masuPort ? 9472,
      nisshiPort ? 9473,
    }:
    let
      destination = port: {
        url = "https://${storeAddress}:${toString port}";
        serverName = "store.example.org";
        caFile = "${certs}/ca.pem";
        tokenFile = tokenFile token;
      };
    in
    {
      imports = [ (machine { inherit spoolLimit; }) ];
      services.hikyaku = {
        # The stores map the tokens to `node:node-a` / `node:node-b`; the default would be the
        # host name `machine` (every push 400 node-mismatch).
        node = "node-a";
        targets.hikyaku = {
          url = "http://127.0.0.1:9471/metrics";
          interval = "1s";
        };
        masu = destination masuPort;
        nisshi = destination nisshiPort;
      };
      # Test node only: kill -9 loops and configuration switches restart it often.
      systemd.services.hikyaku.startLimitIntervalSec = 0;
    };
}
