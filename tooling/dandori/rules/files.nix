# Files targets: their declared files themselves, at their repository paths. Not a derivation:
# nothing to build, consumers copy them where they need them, or join their paths with their
# own in one tree (dandoriPaths).
{ srcs, srcPaths, ... }:
{
  dandoriFiles = true;
  dandoriPaths = srcPaths;
  outPath = srcs;
}
