# Spool limit 2 MiB: ingestion pauses (metric, spool-full event, one skipped-spool-full scrape
# record), journald still holds the generator's lines; raising the limit and restarting resumes
# from the cursor with no loss (ADR 0004). A VM: the limit is raised by a specialisation.
# Ported from nix/tests/spool-full.nix.
{ pkgs, lib }:
{
  machine = {
    imports = [
      ((import ../common/common.nix { inherit pkgs lib; }).machine { spoolLimit = 2097152; })
    ];
    specialisation.big.configuration.services.hikyaku.spoolLimit = lib.mkForce 67108864;
  };
}
