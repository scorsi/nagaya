# shosai (書斎, the study) — Dell Latitude 7440, the owner's personal workstation (nothing work-related).
# A host = its identity + the list of features it imports. Nothing else.
# Not a homelab node: no kekkai, no oroshi, no secrets yet. It must install and rebuild with the
# homelab off: the `scorsi-*` inputs are directories of the monorepo, nothing comes from the homelab.
# Rebuilt on itself: `drs` (nixos-rebuild, see below).
{ config, inputs, ... }:
let
  inherit (config.flake.modules) nixos homeManager;
  inherit (config.kiso) owner stateVersions;
  hostName = "shosai";
in
{
  flake.nixosConfigurations.${hostName} = inputs.nixpkgs.lib.nixosSystem {
    modules = [
      # ─── System features ──────────────────────────────────────────────
      nixos.latitude-7440
      nixos.nix
      nixos.owner
      nixos.home-manager
      nixos.fish
      nixos.sway
      nixos.stylix # in place of kiso's homeManager.theme: both would theme the same programs
      nixos.plymouth
      nixos.desktop-apps
      nixos.claude-code
      nixos.system-tests # dandori's system tests run here (nspawn containers)

      # ─── User features ────────────────────────────────────────────────
      {
        home-manager.users.${owner.name}.imports = [
          homeManager.fish
          homeManager.nushell
          homeManager.ssh
          homeManager.ssh-hosts
          homeManager.git
          homeManager.git-crypt
          homeManager.claude-code
          homeManager.opencode
          homeManager.cli
          homeManager.pay-respects
          homeManager.tmux
          homeManager.kanna
          # The laptop is where code is written: LSP servers and formatters, live config.
          homeManager.kanna-dev
          homeManager.sway
          homeManager.desktop-apps
          homeManager.librewolf
        ];
      }

      # ─── Machine identity ─────────────────────────────────────────────
      (
        { lib, ... }:
        {
          nixpkgs.hostPlatform = "x86_64-linux";
          networking = { inherit hostName; };
          time.timeZone = "Europe/Paris";
          i18n.defaultLocale = "en_GB.UTF-8";
          services.xserver.xkb = {
            layout = "gb";
            # Dead keys, the way the owner types accents: `'` then e gives é, `'` then space a
            # literal apostrophe. Sway reads both back from here (features/sway.nix), and
            # console.useXkbConfig gives the TTYs and the greeter the same thing.
            variant = "intl";
          };
          console.useXkbConfig = true;

          # The LUKS passphrase typed at boot is the only one: greetd opens the owner's session
          # straight after, once per boot. Logging out still lands on tuigreet.
          services.greetd.settings.initial_session = {
            user = owner.name;
            command = "/run/current-system/sw/bin/sway-session"; # features/sway.nix
          };
          system.configurationRevision = inputs.self.rev or inputs.self.dirtyRev or null;
          system.stateVersion = stateVersions.nixos;

          users.users.${owner.name}.extraGroups = [ "networkmanager" ];

          home-manager.users.${owner.name} = {
            # kiso's `drs` is darwin-rebuild. Fetched as the owner (the FIDO2 agent doesn't cross sudo),
            # activated with --sudo.
            programs.fish.shellAbbrs.drs = lib.mkForce "nixos-rebuild switch --sudo --flake ~/${config.kiso.configDir}#${hostName}";

            # The stock compose table turns `'` then c into ć; the owner wants ç, as on us-intl.
            # xkbcommon (sway, foot, GTK, Qt) reads this file when an app starts.
            home.file.".XCompose".text = ''
              include "%L"
              <dead_acute> <c> : "ç" ccedilla
              <dead_acute> <C> : "Ç" Ccedilla
            '';
          };
        }
      )
    ];
  };
}
