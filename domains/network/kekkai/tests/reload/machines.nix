# v0.6 acceptance (docs/milestones.md, ADR 0026, spec §4.1), ported from nix/tests/reload.nix: a
# `switch` that only changes the peer list reloads kekkai-node (SIGHUP) instead of restarting
# it. Adding a peer makes it reachable, removing one makes its handshakes refused, an unchanged
# peer keeps its session (same receiver index), an invalid file changes nothing, and a
# restart-only section restarts. The lighthouse and relay on c reload their peer lists the same
# way. Each configuration change is a specialisation of the same system, switched with
# `switch-to-configuration test` (data.nix gives the script the systems), so the module's reload
# and restart triggers are what is tested.
{ pkgs, lib }:
let
  nat = import ../common/nat.nix { inherit pkgs lib; };
  inherit (nat) keys;
  # c uses the "kekkai 1" vector (the other tests' stranger).
  key = n: keys.${if n == "c" then "stranger" else n};
  number = {
    a = 1;
    b = 2;
    c = 3;
  };
  underlay = n: "192.168.1.${toString number.${n}}";
  overlay4 = n: "10.77.0.${toString number.${n}}";
  overlay6 = n: "fd77::${toString number.${n}}";
  peer = n: {
    publicKey = (key n).public;
    addresses = [
      "${overlay4 n}/32"
      "${overlay6 n}/128"
    ];
    endpoints = [ "${underlay n}:4802" ];
  };
  peers = lib.genAttrs;
  named =
    names:
    peers names (n: {
      publicKey = (key n).public;
    });
  node = name: listed: {
    imports = [
      (nat.interfaces { eth1 = underlay name; })
      ../../nix/modules/node.nix
    ];
    networking.firewall.allowedUDPPorts = [
      4802
      4803
    ];
    environment.systemPackages = [
      pkgs.curl
      pkgs.jq
    ];
    # Stands in for the sops-nix secret (0017).
    environment.etc."kekkai/key" = {
      text = (key name).private + "\n";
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
      peers = peers listed peer;
      metrics.listen = "127.0.0.1:9480";
    };
  };
in
{
  a = {
    imports = [ (node "a" [ "b" ]) ];
    specialisation = {
      added.configuration.services.kekkai-node.peers = lib.mkForce (
        peers [
          "b"
          "c"
        ] peer
      );
      # The daemon refuses a /24 (spec §11), the module's types do not.
      invalid.configuration.services.kekkai-node.peers = lib.mkForce (
        peers [
          "b"
          "c"
        ] peer
        // {
          bad = {
            publicKey = keys.relay.public;
            addresses = [ "10.77.0.9/24" ];
          };
        }
      );
      removed.configuration.services.kekkai-node.peers = lib.mkForce (peers [ "c" ] peer);
      # A restart-only section (spec §4.1).
      port.configuration.services.kekkai-node.listenPort = 4803;
    };
  };
  b = node "b" [
    "a"
    "c"
  ];
  c = {
    imports = [
      (node "c" [
        "a"
        "b"
      ])
      ../../nix/modules/lighthouse.nix
      ../../nix/modules/relay.nix
    ];
    environment.etc."kekkai/lighthouse-key" = {
      text = keys.lighthouse.private + "\n";
      mode = "0400";
      user = "kekkai-lighthouse";
      group = "kekkai-lighthouse";
    };
    environment.etc."kekkai/relay-key" = {
      text = keys.relay.private + "\n";
      mode = "0400";
      user = "kekkai-relay";
      group = "kekkai-relay";
    };
    services.kekkai-lighthouse = {
      enable = true;
      privateKeyFile = "/etc/kekkai/lighthouse-key";
      peers = named [ "a" ];
    };
    services.kekkai-relay = {
      enable = true;
      privateKeyFile = "/etc/kekkai/relay-key";
      peers = named [ "a" ];
    };
    specialisation.added.configuration = {
      services.kekkai-lighthouse.peers = lib.mkForce (named [
        "a"
        "b"
      ]);
      services.kekkai-relay.peers = lib.mkForce (named [
        "a"
        "b"
      ]);
    };
  };
}
