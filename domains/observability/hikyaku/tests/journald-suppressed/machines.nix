# A unit flooding past its journald rate limit: `journald-suppressed` with count > 0, and the
# wording and MESSAGE_ID of the deployed systemd verified (ADR 0003): kept + suppressed = sent.
# Ported from nix/tests/journald-suppressed.nix.
{ pkgs, lib }:
let
  common = import ../common/common.nix { inherit pkgs lib; };
in
{
  machine = {
    imports = [ (common.machine { }) ];
    # common.nix turns journald's global rate limit off for the exact-count tests; with it off
    # the flood's own LogRateLimit* does not limit (no "Suppressed" line). Restore journald's
    # defaults here; this drop-in sorts after rate-limit-off.conf, so it wins.
    environment.etc."systemd/journald.conf.d/rate-limit.conf".text = ''
      [Journal]
      RateLimitIntervalSec=30s
      RateLimitBurst=10000
    '';
    systemd.services.flood = {
      path = [ common.gen ];
      serviceConfig = {
        Type = "oneshot";
        LogRateLimitIntervalSec = "2s";
        LogRateLimitBurst = 100;
      };
      # The suppression message comes with the first line of the next interval.
      script = ''
        gen 1 5000 0 0
        sleep 3
        gen 5001 1 0 0
      '';
    };
  };
}
