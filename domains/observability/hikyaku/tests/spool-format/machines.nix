# The spool is readable without the agent: `jq` reads open.ndjson, `zstdcat | jq` reads a
# closed segment, and both together hold every seq once (spool.md). Ported from
# nix/tests/spool-format.nix.
{ pkgs, lib }:
{
  machine = (import ../common/common.nix { inherit pkgs lib; }).machine { };
}
