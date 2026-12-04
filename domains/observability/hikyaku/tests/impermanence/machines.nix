# tmpfs root, /var/lib/hikyaku and /var/log on persistent volumes. Reboot: same stream ids, no
# loss, no duplicate across boots. Wipe the spool and reboot: new stream ids, the agent starts
# from its declared configuration alone (ADR 0007). A VM: disks and reboots. Ported from
# nix/tests/impermanence.nix.
{ pkgs, lib }:
{
  machine = {
    imports = [ ((import ../common/common.nix { inherit pkgs lib; }).machine { }) ];
    virtualisation.diskImage = null;
    # A persistent node keeps its machine-id: journalctl only reads the journal directory of
    # the current one, so a new id per boot hides the previous boot (a real journal-gap).
    environment.etc."machine-id".text = "6f2a1c9e4b7d4e0f8a3b5c6d7e8f9a0b\n";
    virtualisation.emptyDiskImages = [
      {
        size = 1024;
        driveConfig.deviceExtraOpts.serial = "spool";
      }
      {
        size = 1024;
        driveConfig.deviceExtraOpts.serial = "log";
      }
    ];
    virtualisation.fileSystems."/var/lib/hikyaku" = {
      device = "/dev/disk/by-id/virtio-spool";
      fsType = "ext4";
      autoFormat = true;
    };
    virtualisation.fileSystems."/var/log" = {
      device = "/dev/disk/by-id/virtio-log";
      fsType = "ext4";
      autoFormat = true;
    };
    systemd.services.hikyaku.unitConfig.RequiresMountsFor = [
      "/var/lib/hikyaku"
      "/var/log"
    ];
    # Diagnostics: the state the agent saved when it stopped, kept on the persistent /var/log.
    systemd.services.hikyaku.serviceConfig.ExecStopPost =
      "+${pkgs.coreutils}/bin/cp /var/lib/hikyaku/state.json /var/log/hikyaku-state-at-stop.json";
  };
}
