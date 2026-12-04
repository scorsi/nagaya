# Real ingestion -> committed open/sealed snapshots -> HTTPS query and the shipped client; a
# client-only installation beside. Ported from nix/tests/query.nix.
{ pkgs, lib }:
let
  common = import ../common/common.nix { inherit pkgs lib; };
in
{
  machine = {
    imports = [ common.node ];
    systemd.services.masu.wantedBy = lib.mkForce [ ];
    systemd.services.masu.serviceConfig.EnvironmentFile = "/run/masu-test.env";
    services.masu.query = {
      enable = true;
      listen = [ "0.0.0.0:9474" ];
      tls = {
        certFile = "${common.certs}/leaf.pem";
        keyFile = "${common.certs}/leaf.key";
      };
      tokens = {
        ${common.sha256 common.tokens.reader} = "reader";
        ${common.sha256 common.tokens.nodeA} = "node:node-a";
      };
    };
    systemd.services.masu-query.wantedBy = lib.mkForce [ ];
    programs.masu = {
      enable = true;
      queryUrl = "https://localhost:9474";
      tokenFile = "/run/masu-reader";
      caFile = "${common.certs}/ca.pem";
    };
    environment.systemPackages = [
      pkgs.util-linux
      # The slow request body (test.lua).
      pkgs.openssl
    ];
  };
  client = {
    imports = [ ../../nix/modules/module.nix ];
    services.masu.package = common.package;
    programs.masu = {
      enable = true;
      queryUrl = "https://localhost:9474";
      tokenFile = "/run/masu-reader";
    };
  };
}
