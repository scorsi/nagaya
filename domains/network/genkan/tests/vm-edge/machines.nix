# Ported from nix/vm-test-edge.nix: two genkan instances and a client.
{ pkgs, lib }:
let
  assets = import ./assets.nix { inherit pkgs; };
  inherit (assets) certs backend sshBackend;
  edgeIP = "192.168.1.1";
  homelabIP = "192.168.1.2";
  clientIP = "192.168.1.3";
  metrics = "127.0.0.1:9101";
  interfaces = ifs: {
    networking.useDHCP = false;
    networking.interfaces = lib.mapAttrs (_: address: {
      ipv4.addresses = lib.mkForce [
        {
          inherit address;
          prefixLength = 24;
        }
      ];
      ipv6.addresses = lib.mkForce [ ];
    }) ifs;
  };
in
{
  client = {
    imports = [ (interfaces { eth1 = clientIP; }) ];
    virtualisation.vlans = [ 1 ];
    environment.systemPackages = [
      pkgs.curl
    ];
  };

  edge = {
    imports = [
      (interfaces { eth1 = edgeIP; })
      (import ../../nix/module.nix { packages.${pkgs.stdenv.hostPlatform.system}.genkan = pkgs.genkan; })
    ];
    virtualisation.vlans = [ 1 ];
    services.genkan.package = lib.mkForce pkgs.genkan;
    networking.firewall.allowedTCPPorts = [
      80
      443
      2222
    ];
    services.genkan = {
      enable = true;
      httpRedirect.enable = true;
      listeners.https.address = ":443";
      listeners.ssh.address = ":2222";
      passthrough.homelab-https = {
        listener = "https";
        sni = [ "app.test" ];
        backend = "${homelabIP}:8443";
        sendProxy = true;
        allow = [
          "0.0.0.0/0"
          "::/0"
        ];
      };
      passthrough.denied = {
        listener = "https";
        sni = [ "denied.test" ];
        backend = "${homelabIP}:8443";
        allow = [ "192.0.2.0/24" ];
      };
      passthrough.git-ssh = {
        listener = "ssh";
        backend = "${homelabIP}:2222";
      };
      metrics.listen = metrics;
    };
    environment.systemPackages = [
      pkgs.curl
      pkgs.nisshi
      pkgs.masu
    ];
  };

  homelab = {
    imports = [
      (interfaces { eth1 = homelabIP; })
      (import ../../nix/module.nix { packages.${pkgs.stdenv.hostPlatform.system}.genkan = pkgs.genkan; })
    ];
    virtualisation.vlans = [ 1 ];
    services.genkan.package = lib.mkForce pkgs.genkan;
    networking.firewall.allowedTCPPorts = [
      443
      2222
      8443
    ];
    systemd.services.backend = {
      wantedBy = [ "multi-user.target" ];
      before = [ "genkan.service" ];
      serviceConfig.ExecStart = "${backend}";
    };
    systemd.services.ssh-backend = {
      wantedBy = [ "multi-user.target" ];
      serviceConfig.ExecStart = "${sshBackend}";
    };
    services.genkan = {
      enable = true;
      listeners.lan.address = ":443";
      listeners.edge = {
        address = ":8443";
        acceptProxy = true;
        trustedSources = [ "${edgeIP}/32" ];
      };
      certificates.test = {
        hosts = [
          "app.test"
          "internal.test"
        ];
        cert = "${certs}/leaf.pem";
        key = "${certs}/leaf.key";
      };
      sites."app.test" = {
        backend = "http://127.0.0.1:8080";
        listeners = [
          "lan"
          "edge"
        ];
      };
      sites."internal.test".backend = "http://127.0.0.1:8080";
      metrics.listen = metrics;
    };
    environment.systemPackages = [
      pkgs.curl
      pkgs.iproute2
      pkgs.nisshi
      pkgs.masu
    ];
  };
}
