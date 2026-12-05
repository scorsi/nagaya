# Nix settings common to all machines.
# nix-darwin manages Nix itself (`nix.enable = true`, the default): that's what
# makes `nix.gc`, `nix.optimise`, and later `nix.linux-builder` available.
{ config, ... }:
let
  owner = config.platform.owner.name;

  settings = {
    experimental-features = [
      "nix-command"
      "flakes"
    ];
    # Lets the user push closures (nixos-rebuild --target-host, builders).
    trusted-users = [
      "root"
      owner
    ];
    # A failing build doesn't stop the others: more errors surfaced per switch.
    keep-going = true;
    warn-dirty = false;
    # Auto-GC during builds: below 10 GiB free, collect until 40 GiB free.
    min-free = 10 * 1024 * 1024 * 1024;
    max-free = 40 * 1024 * 1024 * 1024;
  };
in
{
  flake.modules.darwin.nix = {
    nix = {
      inherit settings;
      # Daily GC (03:15): the store otherwise grows without bound.
      gc = {
        automatic = true;
        interval = {
          Hour = 3;
          Minute = 15;
        };
        options = "--delete-older-than 14d";
      };
      optimise.automatic = true;
    };
  };

  flake.modules.nixos.nix = {
    nix = {
      inherit settings;
      gc = {
        automatic = true;
        dates = "daily";
        options = "--delete-older-than 14d";
      };
      optimise.automatic = true;
    };
  };
}
