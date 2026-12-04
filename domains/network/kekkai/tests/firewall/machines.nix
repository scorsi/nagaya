# v0.3 acceptance (docs/milestones.md, ADR 0011, spec §15), ported from nix/tests/firewall.nix:
# the per-peer inbound firewall. a serves DNS-like udp/53 and tcp/53 to every peer; b lets a
# reach tcp/22 and nothing else, and c nothing (default deny). The host firewall trusts kekkai0,
# so every refusal seen here is kekkai's.
{ pkgs, lib }:
let
  all = builtins.fromJSON (builtins.readFile ../common/keys.json);
  # c uses the "kekkai 1" vector.
  keys = {
    inherit (all) a b;
    c = all.stranger;
  };
  number = {
    a = 1;
    b = 2;
    c = 3;
  };
  underlay = n: "192.168.1.${toString number.${n}}";
  overlay4 = n: "10.77.0.${toString number.${n}}";
  overlay6 = n: "fd77::${toString number.${n}}";
  dns = [
    "udp/53"
    "tcp/53"
  ];
  # allow.<node>.<peer>: what <peer> may reach on <node>.
  allow = {
    a = {
      b = dns;
      c = dns;
    };
    b = {
      a = [ "tcp/22" ];
      c = [ ];
    };
    c = {
      a = [ ];
      b = [ ];
    };
  };
  node = name: {
    imports = [ ../../nix/modules/node.nix ];
    networking.interfaces.eth1.ipv4.addresses = lib.mkForce [
      {
        address = underlay name;
        prefixLength = 24;
      }
    ];
    networking.firewall.allowedUDPPorts = [ 4802 ];
    # Only kekkai filters the tunnel.
    networking.firewall.trustedInterfaces = [ "kekkai0" ];
    environment.systemPackages = [
      pkgs.socat
      pkgs.tcpdump
    ];
    environment.etc."kekkai/key" = {
      text = keys.${name}.private + "\n";
      mode = "0400";
      user = "kekkai";
      group = "kekkai";
    };
    services.kekkai-node = {
      enable = true;
      privateKeyFile = "/etc/kekkai/key";
      addresses = [
        "${overlay4 name}/32"
        "${overlay6 name}/128"
      ];
      peers = lib.mapAttrs (peer: rules: {
        publicKey = keys.${peer}.public;
        addresses = [
          "${overlay4 peer}/32"
          "${overlay6 peer}/128"
        ];
        endpoints = [ "${underlay peer}:4802" ];
        allowInbound = rules;
      }) allow.${name};
    };
  };
in
{
  a = node "a";
  b = node "b";
  c = node "c";
}
