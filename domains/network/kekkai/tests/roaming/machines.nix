# v0.4 acceptance (docs/milestones.md, `roaming`), ported from nix/tests/roaming.nix: A and B
# first connect through their LAN addresses (the local endpoints they registered with the public
# lighthouse) behind one cone NAT; A then moves to another network behind another NAT. Its local
# addresses change, so at its next register (spec §13.1) it re-registers and rediscovers B
# (§12.5 rule 3): within 30 s both show a new direct endpoint, each the other's NAT address, and
# ping resumes. B listens on another port than A so that one masquerade keeps both ports. Then
# (v0.6 finding 4) A changes its address on the away LAN, which keeps its public port: its
# keepalive on the change of its local endpoints (§12.4) reopens the way for B's traffic within
# 5 s, with B's session unchanged. test.lua details the timing of both.
{ pkgs, lib }:
let
  nat = import ../common/nat.nix { inherit pkgs lib; };
in
{
  lighthouse = nat.lighthouse;
  home = nat.router {
    public = "192.0.2.1";
    lan = 2;
    inside = "10.2.0.1";
  };
  away = {
    imports = [
      (nat.router {
        public = "192.0.2.2";
        lan = 3;
        inside = "10.1.0.1";
      })
    ];
    environment.systemPackages = [ pkgs.conntrack-tools ];
  };
  # eth1 on the home LAN, eth2 on the away LAN, unconfigured until the move.
  a = nat.node {
    name = "a";
    vlans = [
      2
      3
    ];
    ifs = {
      eth1 = "10.2.0.2";
      eth2 = null;
    };
    gateway = "10.2.0.1";
    peers = [ "b" ];
  };
  b = nat.node {
    name = "b";
    vlans = [ 2 ];
    ifs.eth1 = "10.2.0.3";
    gateway = "10.2.0.1";
    peers = [ "a" ];
    port = 4803;
  };
}
