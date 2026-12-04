# v0.5 acceptance (docs/milestones.md, `relay-upgrade`), ported from nix/tests/relay-upgrade.nix:
# A and B start relayed behind symmetric NATs; the routers then become cone NATs (plain
# `masquerade`, conntrack flushed) and the periodic direct retry (spec §12.3, every 60 s) moves
# both to a direct path within 90 s. The machines of nat-relayed without the stranger.
{ pkgs, lib }:
let
  nat = import ../common/nat.nix { inherit pkgs lib; };
  router = args: {
    imports = [ (nat.router (args // { masquerade = "masquerade fully-random"; })) ];
    environment.systemPackages = [ pkgs.conntrack-tools ];
  };
in
{
  lighthouse.imports = [
    nat.lighthouse
    nat.relay
  ];
  routera = router {
    public = "192.0.2.1";
    lan = 2;
    inside = "10.1.0.1";
  };
  routerb = router {
    public = "192.0.2.2";
    lan = 3;
    inside = "10.2.0.1";
  };
  a = nat.node {
    name = "a";
    vlans = [ 2 ];
    ifs.eth1 = "10.1.0.2";
    gateway = "10.1.0.1";
    peers = [ "b" ];
    relay = true;
  };
  b = nat.node {
    name = "b";
    vlans = [ 3 ];
    ifs.eth1 = "10.2.0.2";
    gateway = "10.2.0.1";
    peers = [ "a" ];
    relay = true;
  };
}
