# Shared machines of the v0.4 and v0.5 system tests (docs/milestones.md), ported from
# nix/tests/nat-common.nix: nftables NAT routers (`masquerade`, a cone NAT for ADR 0020, or
# `masquerade fully-random`, a symmetric one), a public lighthouse, a public relay and nodes that
# know no endpoint of each other. Addresses are documentation ranges; keys are keys.json's.
{ pkgs, lib }:
rec {
  keys = builtins.fromJSON (builtins.readFile ./keys.json);
  number = {
    a = 1;
    b = 2;
    stranger = 3;
  };
  overlay4 = n: "10.77.0.${toString number.${n}}";
  overlay6 = n: "fd77::${toString number.${n}}";
  # vlan 1 is the public network.
  lighthouseIp = "192.0.2.10";

  # Only the addresses a test gives, IPv4 only.
  interfaces = ifs: {
    networking.useDHCP = false;
    networking.interfaces = lib.mapAttrs (_: address: {
      ipv4.addresses = lib.mkForce (
        lib.optional (address != null) {
          inherit address;
          prefixLength = 24;
        }
      );
      ipv6.addresses = lib.mkForce [ ];
    }) ifs;
  };

  # eth1 on the public vlan 1, eth2 on `lan`: masquerade out of eth1. Another `masquerade`
  # statement applies to the LAN's datagrams only, so that the router's own (the nat-relayed
  # stranger's) keep their source port.
  router =
    {
      public,
      lan,
      inside,
      masquerade ? "masquerade",
    }:
    let
      lanNet = lib.concatStringsSep "." (lib.init (lib.splitString "." inside) ++ [ "0" ]);
      match = lib.optionalString (masquerade != "masquerade") "ip saddr ${lanNet}/24 ";
    in
    {
      imports = [
        (interfaces {
          eth1 = public;
          eth2 = inside;
        })
      ];
      virtualisation.vlans = [
        1
        lan
      ];
      boot.kernel.sysctl."net.ipv4.ip_forward" = 1;
      # Like a real NAT router, drop unsolicited datagrams to itself (input only; forwarding
      # is not filtered). Accepted, each one confirmed a conntrack entry that made masquerade
      # map the inside host's later flow towards that sender to another port: a peer's
      # datagrams arriving before the inside host's own then blocked the hole punch for as
      # long as they were retransmitted (spec §13.2).
      networking.firewall.enable = true;
      networking.nftables = {
        enable = true;
        tables.nat = {
          family = "ip";
          content = ''
            chain postrouting {
              type nat hook postrouting priority srcnat; policy accept;
              ${match}oifname "eth1" ${masquerade}
            }
          '';
        };
      };
    };

  lighthouse = {
    imports = [
      ../../nix/modules/lighthouse.nix
      (interfaces { eth1 = lighthouseIp; })
    ];
    virtualisation.vlans = [ 1 ];
    networking.firewall.allowedUDPPorts = [ 4800 ];
    environment.systemPackages = [
      pkgs.jq
      pkgs.curl
    ];
    environment.etc."kekkai/lighthouse-key" = {
      text = keys.lighthouse.private + "\n";
      mode = "0400";
      user = "kekkai-lighthouse";
      group = "kekkai-lighthouse";
    };
    services.kekkai-lighthouse = {
      enable = true;
      privateKeyFile = "/etc/kekkai/lighthouse-key";
      # The stranger is not listed.
      peers = lib.genAttrs [ "a" "b" ] (n: {
        publicKey = keys.${n}.public;
      });
      metrics.listen = "127.0.0.1:9481";
    };
  };

  # The log and metric validators (0019), for the tests checking journals and expositions; they
  # depend on //domains/observability/nisshi/nisshi and //domains/observability/masu/masu.
  validators = {
    environment.systemPackages = [
      pkgs.nisshi
      pkgs.masu
    ];
  };

  # The relay service, beside the lighthouse on its public machine (0005: roles, not hosts).
  relay = {
    imports = [ ../../nix/modules/relay.nix ];
    networking.firewall.allowedUDPPorts = [ 4801 ];
    environment.systemPackages = [ pkgs.tcpdump ];
    environment.etc."kekkai/relay-key" = {
      text = keys.relay.private + "\n";
      mode = "0400";
      user = "kekkai-relay";
      group = "kekkai-relay";
    };
    services.kekkai-relay = {
      enable = true;
      privateKeyFile = "/etc/kekkai/relay-key";
      # The stranger is not listed.
      peers = lib.genAttrs [ "a" "b" ] (n: {
        publicKey = keys.${n}.public;
      });
      metrics.listen = "127.0.0.1:9482";
    };
  };

  # The kekkai-node service with no static endpoint: everything comes from the lighthouse.
  # Without network settings, so that a router can also run one (the nat-direct stranger).
  kekkaiNode =
    {
      name,
      peers,
      port ? 4802,
      relay ? false,
    }:
    {
      imports = [ ../../nix/modules/node.nix ];
      networking.firewall.allowedUDPPorts = [ port ];
      environment.systemPackages = [
        pkgs.jq
        pkgs.curl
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
        listenPort = port;
        addresses = [
          "${overlay4 name}/32"
          "${overlay6 name}/128"
        ];
        peers = lib.genAttrs peers (n: {
          publicKey = keys.${n}.public;
          addresses = [
            "${overlay4 n}/32"
            "${overlay6 n}/128"
          ];
        });
        lighthouses = [
          {
            publicKey = keys.lighthouse.public;
            endpoint = "${lighthouseIp}:4800";
          }
        ];
        relays = lib.optional relay {
          publicKey = keys.relay.public;
          endpoint = "${lighthouseIp}:4801";
        };
        metrics.listen = "127.0.0.1:9480";
      };
    };

  # A node on its own LAN.
  node =
    {
      name,
      vlans,
      ifs,
      gateway,
      peers,
      port ? 4802,
      relay ? false,
    }:
    {
      imports = [
        (kekkaiNode {
          inherit
            name
            peers
            port
            relay
            ;
        })
        (interfaces ifs)
      ];
      virtualisation.vlans = vlans;
      networking.defaultGateway = {
        address = gateway;
        interface = "eth1";
      };
    };
}
