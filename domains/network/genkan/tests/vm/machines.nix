# Ported from nix/vm-test.nix: one machine, genkan in front of one HTTP backend and one static
# root, two hostnames, self-signed certificates.
{ pkgs, lib }:
let
  assets = import ./assets.nix { inherit pkgs; };
  inherit (assets)
    certs
    site
    ;
  dir = "/var/lib/hanko/test";
  late = "/var/lib/hanko/late";
  metrics = "127.0.0.1:9101";
in
{
  machine = {
    imports = [
      (import ../../nix/module.nix {
        packages.${pkgs.stdenv.hostPlatform.system}.genkan = pkgs.genkan-server;
      })
    ];

    systemd.services.backend = {
      wantedBy = [ "multi-user.target" ];
      before = [ "genkan.service" ];
      serviceConfig.ExecStart = "${pkgs.genkan-testkit}/bin/genkan-testkit http-echo";
    };

    systemd.services.h2c-backend = {
      wantedBy = [ "multi-user.target" ];
      before = [ "genkan.service" ];
      serviceConfig.ExecStart = "${pkgs.genkan-testkit}/bin/genkan-testkit h2c server 127.0.0.1:8081";
    };

    systemd.tmpfiles.rules = [
      "d /var/lib/hanko 0755 root root -"
      "d ${dir} 2750 root genkan -"
      "C ${dir}/fullchain.pem 0640 root genkan - ${certs}/first.pem"
      "C ${dir}/key.pem 0640 root genkan - ${certs}/first.key"
    ];

    services.genkan = {
      enable = true;
      certificates.test = {
        hosts = [
          "app.test"
          "site.test"
          "grpc.test"
        ];
        cert = "${dir}/fullchain.pem";
        key = "${dir}/key.pem";
      };
      certificates.late = {
        hosts = [ "late.test" ];
        cert = "${late}/fullchain.pem";
        key = "${late}/key.pem";
      };
      sites."app.test".backend = "http://127.0.0.1:8080";
      sites."late.test".backend = "http://127.0.0.1:8080";
      sites."site.test".root = site;
      sites."grpc.test" = {
        backend = "http://127.0.0.1:8081";
        h2c = true;
        progressTimeout = "10m";
      };
      metrics.listen = metrics;
    };

    environment.systemPackages = [
      pkgs.curl
      pkgs.openssl
      pkgs.iproute2
      pkgs.nisshi
      pkgs.masu
    ];
  };
}
