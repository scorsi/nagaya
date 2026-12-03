# The files the nodes' daemons start from, before the script adds `[pki]` to them.
{ nodes, ... }:
{
  base = {
    a = "${nodes.a.services.kekkai-node.configFile}";
    c = "${nodes.c.services.kekkai-node.configFile}";
  };
}
