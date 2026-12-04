# v0.2 acceptance (docs/milestones.md), as a dandori system test (dandori ADR 0007): two nodes on
# one network ping each other over the overlay, a third with an unlisted key gets only silence.
# Ported from nix/tests/two-nodes.nix, logs and metrics included
# (nisshi's and masu's validators, 0019). The keys (../common/keys.json) and the addresses
# (data.json) are read by the script too.
{ pkgs, lib }:
let
  data = builtins.fromJSON (builtins.readFile ./data.json) // {
    keys = builtins.fromJSON (builtins.readFile ../common/keys.json);
  };
  underlay = n: "192.168.1.${toString data.number.${n}}";
  overlay4 = n: "10.77.0.${toString data.number.${n}}";
  overlay6 = n: "fd77::${toString data.number.${n}}";
  peer = n: {
    publicKey = data.keys.${n}.public;
    addresses = [
      "${overlay4 n}/32"
      "${overlay6 n}/128"
    ];
    endpoints = [ "${underlay n}:4802" ];
  };
  node = name: peers: {
    imports = [ ../../nix/modules/node.nix ];
    networking.firewall.allowedUDPPorts = [ 4802 ];
    environment.systemPackages = [
      pkgs.tcpdump
      pkgs.curl
      # The log and metric validators (0019).
      pkgs.nisshi
      pkgs.masu
    ];
    # Stands in for the sops-nix secret: owned by the service user, mode 0400 (0017).
    environment.etc."kekkai/key" = {
      text = data.keys.${name}.private + "\n";
      mode = "0400";
      user = "kekkai";
      group = "kekkai";
    };
    users.users.alice.isNormalUser = true;
    users.users.mallory.isNormalUser = true;
    services.kekkai-node = {
      enable = true;
      privateKeyFile = "/etc/kekkai/key";
      addresses = [
        "${overlay4 name}/32"
        "${overlay6 name}/128"
      ];
      peers = lib.genAttrs peers peer;
      operators = [ "alice" ];
      metrics.listen = "127.0.0.1:9480";
    };
  };
in
{
  a = node "a" [ "b" ];
  b = node "b" [ "a" ];
  # Lists b, but b does not list it.
  stranger = node "stranger" [ "b" ];
}
