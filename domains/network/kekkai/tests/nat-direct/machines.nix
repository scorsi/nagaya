# v0.4 acceptance (docs/milestones.md, `nat-direct`), ported from nix/tests/nat-direct.nix: A and
# B each behind its own cone NAT (nftables `masquerade`), the lighthouse on a third, public
# network. Neither node knows the other's endpoint from configuration; they find each other
# through the lighthouse and hold a direct path that survives the lighthouse's stop. An
# unlisted key gets no answer from the lighthouse. Logs and metrics pass nisshi's
# and masu's validators (0019).
#
# The stranger is a kekkai-node on router A, on the public network, configured with the
# lighthouse but not listed by it. Its datagrams leave from 192.0.2.1 like A's masqueraded
# ones, so the silence check tells them apart by its own listen port, 4809.
{ pkgs, lib }:
let
  nat = import ../common/nat.nix { inherit pkgs lib; };
in
{
  lighthouse.imports = [
    nat.lighthouse
    nat.validators
  ];
  routera = {
    imports = [
      (nat.router {
        public = "192.0.2.1";
        lan = 2;
        inside = "10.1.0.1";
      })
      (nat.kekkaiNode {
        name = "stranger";
        peers = [ "b" ];
        port = 4809;
      })
    ];
  };
  routerb = nat.router {
    public = "192.0.2.2";
    lan = 3;
    inside = "10.2.0.1";
  };
  a.imports = [
    nat.validators
    (nat.node {
      name = "a";
      vlans = [ 2 ];
      ifs.eth1 = "10.1.0.2";
      gateway = "10.1.0.1";
      peers = [ "b" ];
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
    })
  ];
}
