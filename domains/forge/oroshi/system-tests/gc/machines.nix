# O2 task 12: retention, roots and blob sweep through the real units (ADRs 0005, 0011, 0012 and
# 0028), ported from nix/test-gc.nix; a VM test: only the `cache` clock moves, and the builder
# builds and uploads in its own store.
{ pkgs, lib }:
let
  cacheUrl = "http://cache:8080/nix";
  uploadUrl = "${cacheUrl}?compression=zstd";
  # Test-only key and token, as in the tls-boundary test.
  signingKey = ../../nix/fixtures/tls-boundary/signing.sec;
  publicKey = lib.fileContents ../../nix/fixtures/tls-boundary/signing.pub;
  token = "oroshi-gc-test-builder-token";
  hook = pkgs.writeShellScript "oroshi-upload" ''
    set -eu
    export NIX_CONFIG="experimental-features = nix-command
    netrc-file = /root/cache.netrc"
    ${pkgs.nix}/bin/nix copy --to '${uploadUrl}' $OUT_PATHS
  '';
in
{
  cache = {
    imports = [ (import ../oroshi.nix pkgs) ];
    services.oroshi = {
      enable = true;
      listen = "127.0.0.1:8081";
      metrics.listen = "127.0.0.1:9000";
      # No storage.maxBytes (ADR 0027): expiry alone bounds this cache.
      retention.days = 1;
      tokens.builder = {
        sha256 = builtins.hashString "sha256" token;
        scopes = [
          "nix:write"
          "nix:pin"
        ];
      };
      nix.trustedKeys = [ publicKey ];
    };
    # The test moves this clock; nothing may move it back.
    services.timesyncd.enable = lib.mkForce false;
    networking.firewall.allowedTCPPorts = [ 8080 ];
    # Stands in for the deployment's proxy: oroshi accepts loopback peers only.
    systemd.services.oroshi-relay = {
      wantedBy = [ "multi-user.target" ];
      serviceConfig.ExecStart = "${pkgs.socat}/bin/socat TCP-LISTEN:8080,fork,reuseaddr TCP:127.0.0.1:8081";
    };
    environment.systemPackages = [
      pkgs.curl
      # The log and metric validators (ADR 0012).
      pkgs.nisshi
      pkgs.masu
    ];
  };

  builder = {
    nix.settings = {
      experimental-features = [ "nix-command" ];
      substituters = [ ];
      builders = lib.mkForce null;
      secret-key-files = [ "${signingKey}" ];
      post-build-hook = hook;
    };
    environment.systemPackages = [
      pkgs.bash
      pkgs.coreutils
      pkgs.curl
    ];
    # Runs outside the driver's shell so the cache can start gc while the hook uploads.
    environment.etc."oroshi-concurrent-build".source =
      pkgs.writeShellScript "oroshi-concurrent-build" ''
        export PATH=/run/current-system/sw/bin:$PATH
        if nix-store --realise "$1" --option substituters "" --option builders ""; then
          echo ok > /root/concurrent-result
        else
          echo failed > /root/concurrent-result
        fi
      '';
    # `a` references `b` and itself.
    environment.etc."oroshi-closure.nix".text = ''
      { nonce }:
      let
        b = builtins.derivation {
          name = "oroshi-b-''${nonce}";
          system = "${pkgs.stdenv.hostPlatform.system}";
          builder = (builtins.storePath "${pkgs.bash}") + "/bin/bash";
          args = [ "-c" "echo dependency-''${nonce} > $out" ];
        };
        a = builtins.derivation {
          name = "oroshi-a-''${nonce}";
          system = "${pkgs.stdenv.hostPlatform.system}";
          builder = (builtins.storePath "${pkgs.bash}") + "/bin/bash";
          args = [ "-c" "printf '%s\\n' ''${b} $out > $out" ];
        };
      in { inherit a b; }
    '';
    # Large enough for its upload to be in flight while gc runs.
    environment.etc."oroshi-large.nix".text = ''
      { nonce }:
      builtins.derivation {
        name = "oroshi-large-''${nonce}";
        system = "${pkgs.stdenv.hostPlatform.system}";
        builder = (builtins.storePath "${pkgs.bash}") + "/bin/bash";
        args = [ "-c" "''${builtins.storePath "${pkgs.coreutils}"}/bin/head -c 67108864 /dev/urandom > $out" ];
      }
    '';
  };

  host = {
    nix.settings = {
      experimental-features = [ "nix-command" ];
      substituters = [ cacheUrl ];
      trusted-public-keys = [ publicKey ];
      builders = lib.mkForce null;
      max-jobs = 0;
      fallback = false;
    };
  };
}
