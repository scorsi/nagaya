# Files targets: their declared files themselves, at their repository paths. Not a derivation:
# nothing to build, consumers copy them where they need them.
{ srcs, ... }:
{
  dandoriFiles = true;
  outPath = srcs;
}
