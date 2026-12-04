# M2: generator at 2000 lines/s, the agent killed with SIGKILL five times at random moments while
# it pushes: every `n` once in nisshi, `(stream, seq)` unique and dense in both stores (a batch
# cut by the kill is resent from acked_seq + 1, the stores drop what they had, ADR 0005). Ported
# from nix/tests/kill-nine-push.nix.
{ pkgs, lib }:
let
  common = import ../common/common.nix { inherit pkgs lib; };
in
{
  machine = common.agent { };
  inherit (common) store;
}
