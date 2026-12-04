# Every scenario of fixtures/delivery/ (mirror of nisshi's, ADR 0009) through the test pusher
# against masu.service, each on a fresh archive. The archive lives on a 64 MiB tmpfs so that the
# disk-full scenario can fill it below `diskReserve`. After disk-full: `masu-store verify` passes
# and `zstd -t` accepts every file. Ported from nix/tests/delivery.nix.
{ pkgs, lib }:
{
  machine = {
    imports = [ (import ../common/common.nix { inherit pkgs lib; }).node ];
    fileSystems."/var/lib/masu" = {
      device = "masu-data";
      fsType = "tmpfs";
      options = [
        "size=64M"
        "mode=0750"
      ];
    };
  };
}
