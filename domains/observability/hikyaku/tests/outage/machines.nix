# M2: the stores stopped for the time-scaled hour (ADR 0008: 2 minutes with 1 s scrapes, the
# record count of an hour at 30 s), generator and scrapes running: once they are back, every `n`
# is in nisshi once, the agent's 1 s scrapes cover the outage in masu, `(stream, seq)` unique and
# dense in both, fully acked closed segments deleted (ADR 0005). Ported from nix/tests/outage.nix.
{ pkgs, lib }:
let
  common = import ../common/common.nix { inherit pkgs lib; };
in
{
  machine = common.agent { };
  inherit (common) store;
}
