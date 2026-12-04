# Generator at 2000 lines/s, the agent killed with SIGKILL five times at random moments: the
# spool holds n = 1..N exactly once, (stream, seq) unique, no gap (ADR 0004: exactly once into
# the spool). Ported from nix/tests/kill-nine.nix.
{ pkgs, lib }:
{
  machine = (import ../common/common.nix { inherit pkgs lib; }).machine { };
}
