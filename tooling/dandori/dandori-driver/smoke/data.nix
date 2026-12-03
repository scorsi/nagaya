# What smoke.lua reads with dandori.data(): values of the machines' configurations.
{ lib, nodes, ... }:
{
  hostnames = lib.mapAttrs (_: n: n.networking.hostName) nodes;
  system_a = nodes.a.system.build.toplevel;
}
