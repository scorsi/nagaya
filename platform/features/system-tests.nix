# Builds that run NixOS machines as systemd-nspawn containers: dandori's system tests (dandori
# ADR 0007). Such a build declares the `uid-range` system feature and gets 65536 UIDs in a user
# namespace, root inside it, and its own cgroup. The owner is a trusted user of the daemon and
# can already create user namespaces: this adds little to what code running as them reaches.
# Only hosts that build those tests import it; with auto-allocate-uids, NixOS drops the nixbld
# users.
{
  flake.modules.nixos.system-tests = {
    nix.settings = {
      experimental-features = [
        "auto-allocate-uids"
        "cgroups"
      ];
      auto-allocate-uids = true;
      use-cgroups = true;
      # Merged with NixOS' own (kvm, nixos-test, ...), not in place of them.
      system-features = [ "uid-range" ];
      # The machines' TUN devices (kekkai-node's overlay): systemd-nspawn passes the host's into
      # each container. Every build sees it, but only one that is root in its user namespace
      # (uid-range) can create an interface with it; it is 0666 on the host anyway.
      extra-sandbox-paths = [ "/dev/net/tun" ];
    };
  };
}
