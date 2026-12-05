# Flake-level options, shared by every feature and every host.
# Each file under modules/ reads `config.platform.*` in its closure, then injects
# it into its darwin / nixos / homeManager pieces.
{ lib, ... }:
let
  inherit (lib) mkOption types;
in
{
  options.platform = {
    owner = mkOption {
      description = "Primary user, identical on every machine.";
      type = types.submodule {
        options = {
          name = mkOption {
            type = types.str;
            description = "Short account name (the one from `whoami` on the Mac).";
          };
          fullName = mkOption {
            type = types.str;
            description = "Display name (git, macOS account).";
          };
          email = mkOption {
            type = types.str;
            description = "Git commit email.";
          };
          sshKeys = mkOption {
            type = types.listOf (
              types.submodule {
                options = {
                  aaguid = mkOption {
                    type = types.str;
                    description = "FIDO2 model identifier (`fido2-token -I`), to find the plugged-in device at signing time.";
                  };
                  key = mkOption {
                    type = types.str;
                    description = "SSH public key (sk-ssh-ed25519@openssh.com ...).";
                  };
                };
              }
            );
            default = [ ];
            description = "FIDO2 keys allowed to connect to each machine.";
          };
        };
      };
    };

    configDir = mkOption {
      type = types.str;
      example = "nix-config";
      description = ''
        Where the consuming flake is cloned, relative to the home directory: `drs` rebuilds from there.
      '';
    };

    reposDir = mkOption {
      type = types.str;
      default = "repositories";
      description = ''
        Where clones of the owner's other repos live, relative to the home directory (kanna's
        live clone is <reposDir>/kanna, see the `kanna-dev` feature).
      '';
    };

    checkOwnChecksOnly = mkOption {
      type = types.bool;
      default = false;
      description = ''
        Whether `nix run .#check` builds only this flake's own checks, under their names at the
        root of its git repository, instead of a `nix flake check` of the whole repository: for a
        flake inside a monorepo whose root re-exports heavier checks of other projects.
      '';
    };

    stateVersions = mkOption {
      description = ''
        State version of each tool. These lock in compatibility choices
        and only change by reading release notes, never just to "update".
      '';
      type = types.attrsOf types.anything;
    };
  };
}
