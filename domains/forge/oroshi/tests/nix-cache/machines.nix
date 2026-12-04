# O1 tasks 15 and 16: stock-client round trips, refusals and restart (ADRs 0006, 0007, 0008,
# 0011 and 0012), ported from nix/test-nix-cache.nix; a VM test: the builder and the host build,
# sign and substitute in their own stores.
{ pkgs, lib }:
let
  values = import ./values.nix { inherit lib; };
  cacheUrl = "http://cache:8080/nix";
  uploadUrl = "${cacheUrl}?compression=zstd";
  hook = pkgs.writeShellScript "oroshi-upload" ''
    set -eu
    export NIX_CONFIG="experimental-features = nix-command
    netrc-file = /root/cache.netrc"
    ${pkgs.nix}/bin/nix copy --to '${uploadUrl}' $OUT_PATHS
    printf '%s\n' $OUT_PATHS >> /root/uploaded-paths
  '';
in
{
  cache = {
    imports = [ (import ../common/oroshi.nix pkgs) ];
    services.oroshi = {
      enable = true;
      listen = "127.0.0.1:8081";
      metrics.listen = "127.0.0.1:9000";
      tokens.builder = {
        sha256 = values.templateHash;
        scopes = [ "nix:write" ];
      };
      tokens.reader = {
        sha256 = builtins.hashString "sha256" values.readerToken;
        scopes = [ "nix:read" ];
      };
      nix = {
        trustedKeys = [
          values.templateKey
          values.upstreamTemplateKey
        ];
        inherit (values) maxNarBytes;
      };
      storage.maxBytes = values.templateMaxBytes;
    };
    networking.firewall.allowedTCPPorts = [ 8080 ];
    # Stands in for the deployment's proxy: oroshi accepts loopback peers only.
    # A byte relay keeps the clients' exact HTTP exchanges (Expect, early refusals).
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
    # The script provisions the generated public key and hash before starting the service.
    systemd.services.oroshi = {
      wantedBy = lib.mkForce [ ];
      serviceConfig.ExecStart = lib.mkForce "${pkgs.oroshi-server}/bin/oroshi-server serve --config /run/oroshi-test.toml";
    };
  };

  builder = {
    nix.settings = {
      experimental-features = [ "nix-command" ];
      substituters = [ ];
      builders = lib.mkForce null;
      secret-key-files = [ "/root/builder.sec" ];
      post-build-hook = hook;
      netrc-file = "/root/cache.netrc";
    };
    # Only the shell is an input; the outputs are created inside the VM.
    environment.systemPackages = [
      pkgs.bash
      pkgs.curl
    ];
    environment.etc."oroshi-closure.nix".text = ''
      { nonce }:
      let
        b = builtins.derivation {
          name = "oroshi-b-''${nonce}";
          system = "${pkgs.stdenv.hostPlatform.system}";
          builder = (builtins.storePath "${pkgs.bash}") + "/bin/bash";
          args = [ "-c" "set -eu; echo built-b-in-vm >&2; echo dependency > $out" ];
        };
        a = builtins.derivation {
          name = "oroshi-a-''${nonce}";
          system = "${pkgs.stdenv.hostPlatform.system}";
          builder = (builtins.storePath "${pkgs.bash}") + "/bin/bash";
          args = [ "-c" "set -eu; echo built-a-in-vm >&2; read -r value < ''${b}; printf '%s\\n' \"$value\" ''${b} > $out" ];
        };
      in { inherit a b; }
    '';
    # Built locally on top of a path substituted from the VM "upstream".
    environment.etc."oroshi-mixed.nix".text = ''
      { upstream }:
      builtins.derivation {
        name = "oroshi-mixed";
        system = "${pkgs.stdenv.hostPlatform.system}";
        builder = (builtins.storePath "${pkgs.bash}") + "/bin/bash";
        args = [ "-c" "set -eu; read -r value < ''${builtins.storePath upstream}; printf '%s\\n' \"$value\" ''${builtins.storePath upstream} > $out" ];
      }
    '';
    # Added, not built: no post-build-hook upload.
    environment.etc."oroshi-refusal.nix".text = ''
      { nonce }:
      let
        d = builtins.toFile "oroshi-refusal-d-''${nonce}" "dependency ''${nonce}\n";
      in
      {
        inherit d;
        r = builtins.toFile "oroshi-refusal-r-''${nonce}" "''${d}\n";
      }
    '';
  };

  host = {
    nix.settings = {
      experimental-features = [ "nix-command" ];
      substituters = [ cacheUrl ];
      trusted-public-keys = [ values.templateKey ];
      builders = lib.mkForce null;
      max-jobs = 0;
      fallback = false;
      netrc-file = "/etc/nix/netrc";
    };
    environment.systemPackages = [ pkgs.curl ];
  };
}
