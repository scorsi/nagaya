# Own journal valid for nisshi, own /metrics valid for masu, an invalid schema line and a
# reserved-field line stored as `unparsed` with the expected reason, idle RSS recorded. Ported
# from nix/tests/basic.nix.
{ pkgs, lib }:
let
  common = import ../common/common.nix { inherit pkgs lib; };
in
{
  machine = {
    imports = [ (common.machine { }) ];
    systemd.services.badlines = {
      serviceConfig.Type = "oneshot";
      script = ''
        echo '{"v":1,"level":"info","event":"x"}'
        echo '{"v":1,"ts":"2026-10-19T08:14:03.512004117Z","level":"info","event":"x","node":"b"}'
        echo 'plain third-party line'
        echo '{"v":1,"ts":"2026-10-19T08:14:03.512004117Z","level":"info","event":"kept","n":1}'
      '';
    };
  };
}
