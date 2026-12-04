# The systems the script switches the specialisations of.
{ nodes, ... }:
{
  system = {
    a = "${nodes.a.system.build.toplevel}";
    c = "${nodes.c.system.build.toplevel}";
  };
}
