# v0.5 acceptance (docs/milestones.md, `nat-relayed`), ported from nix/tests/nat-relayed.nix: A
# and B each behind its own symmetric NAT (nftables `masquerade fully-random`), the lighthouse
# and the relay on a third, public network. No direct handshake can complete; both nodes report
# `path = relayed` with the relay's key, ping works, and the relay host never sees the
# plaintext of what it forwards. The relay's per-sender counters grow, and a key it does not
# list gets nothing from it. Logs and metrics pass nisshi's and masu's
# validators (0019).
#
# The lighthouse and the relay share the public machine (roles, not hosts, ADR 0005), and the
# stranger is a kekkai-node on router A, as in nat-direct.
{ pkgs, lib }:
let
  nat = import ../common/nat.nix { inherit pkgs lib; };
  # `masquerade fully-random`: a new random public port per flow, a symmetric NAT.
  symmetric = "masquerade fully-random";
in
{
  lighthouse.imports = [
    nat.lighthouse
    nat.relay
    nat.validators
  ];
  routera.imports = [
    (nat.router {
      public = "192.0.2.1";
      lan = 2;
      inside = "10.1.0.1";
      masquerade = symmetric;
    })
    (nat.kekkaiNode {
      name = "stranger";
      peers = [ "b" ];
      port = 4809;
      relay = true;
    })
  ];
  routerb = nat.router {
    public = "192.0.2.2";
    lan = 3;
    inside = "10.2.0.1";
    masquerade = symmetric;
  };
  a.imports = [
    nat.validators
    (nat.node {
      name = "a";
      vlans = [ 2 ];
      ifs.eth1 = "10.1.0.2";
      gateway = "10.1.0.1";
      peers = [ "b" ];
      relay = true;
    })
  ];
  b.imports = [
    nat.validators
    (nat.node {
      name = "b";
      vlans = [ 3 ];
      ifs.eth1 = "10.2.0.2";
      gateway = "10.2.0.1";
      peers = [ "a" ];
      relay = true;
    })
  ];
}
