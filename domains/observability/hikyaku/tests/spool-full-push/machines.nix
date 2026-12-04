# M2: the spool fills (2 MiB) while the stores are down. masu comes back first: nisshi still
# down, the logs backlog keeps the spool full and masu's /v1/status shows the agent `paused:
# true`, masu holds the agent's `skipped-spool-full` scrape record of `hikyaku`. Then nisshi: its
# first push says `paused: true`, nisshi holds the `spool-full` event, and the acked spool is
# emptied at once (ADR 0012): ingestion resumes and every generated line is delivered. ADR 0004
# pauses every scrape, the agent's own included: no stored scrape carries `hikyaku_spool_paused
# 1` (ADR 0009, rejected; milestone M2 asks for the skipped record). Ported from
# nix/tests/spool-full-push.nix.
{ pkgs, lib }:
let
  common = import ../common/common.nix { inherit pkgs lib; };
in
{
  machine = common.agent { spoolLimit = 2097152; };
  inherit (common) store;
}
