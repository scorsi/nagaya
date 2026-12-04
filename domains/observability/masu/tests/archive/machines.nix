# The archive over a faked clock (`MASU_TEST_NOW`, read at start-up): open day readable with
# `zstdcat | jq`, stored records byte-identical to the pushed ones plus a `recv_ts` of the file's
# day, seal at start-up (manifest checked with `zstdcat | sha256sum` and `jq`), `masu-store read`
# over an interval, `masu-store verify`, `/v1/status`, own `/metrics` through `masu validate`,
# retention keeping manifests, logs in nisshi's schema, unit hardening. Ported from
# nix/tests/archive.nix.
{ pkgs, lib }:
{
  machine = {
    imports = [ (import ../common/common.nix { inherit pkgs lib; }).node ];
    services.masu.retentionDays = 1;
    # The test starts the service itself, after writing the faked clock.
    systemd.services.masu.wantedBy = lib.mkForce [ ];
    systemd.services.masu.serviceConfig.EnvironmentFile = "/run/masu-test.env";
  };
}
