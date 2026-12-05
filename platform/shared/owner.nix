# The repository's only identity file: adapt before the first switch. The options are declared
# by the features (shared/options.nix and the like), the values are the homelab's.
{
  platform.owner = {
    name = "scorsi"; # TODO: must match `whoami` on the Mac (checked by the bootstrap script)
    fullName = "scorsi";
    email = "8389441+scorsi@users.noreply.github.com";

    # sshKeys, in shared/private/keys.nix (encrypted, see .gitattributes): FIDO2 keys (YubiKey, Thetis),
    # SSH login to the machines AND commit signing. One key per device, generated with:
    #   ssh-keygen -t ed25519-sk -O resident -C "scorsi@<device>"
    # No -O verify-required: ssh-agent (a LaunchAgent, no terminal) can't prompt
    # for the PIN at signing time ("agent refused operation"). Touch only is required;
    # the device PIN is still useful for managing resident credentials (fido2-token -L -r/-D).
    # aaguid: FIDO2 model identifier (`fido2-token -I`), used to pick the signing key
    # based on the device actually plugged in (features/git.nix).
  };

  # Where the bootstrap script clones the monorepo, whose root flake `drs` rebuilds from; kanna's
  # live clone (kanna-dev) is its kanna/ directory.
  platform.configDir = "repositories/nagaya";
  platform.reposDir = "repositories/nagaya";
  # The root flake also re-exports every product's checks, NixOS VM tests included: too heavy at once.
  platform.checkOwnChecksOnly = true;

  platform.stateVersions = {
    darwin = 6;
    nixos = "26.05";
    homeManager = "26.05";
  };
}
