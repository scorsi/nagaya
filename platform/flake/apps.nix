# Flake apps, via `nix run .#<name>` in the consuming flake:
#   switch [flags] → rebuild this Mac (its host name) + diff generations (sudo asked by darwin-rebuild)
#   check [flags]  → nix flake check, on every system; with `platform.checkOwnChecksOnly`, builds only
#                    this flake's checks (the hosts of the current system included), memory-capped
# Extra flags (e.g. `--override-input <input> path:…`) are passed to the Nix commands.
#   fmt    → nix fmt
{
  config,
  lib,
  inputs,
  ...
}:
let
  inherit (config.platform) checkOwnChecksOnly;
in
{
  perSystem =
    {
      config,
      pkgs,
      system,
      ...
    }:
    {
      apps =
        lib.optionalAttrs (lib.hasSuffix "darwin" system) {
          switch = {
            type = "app";
            program = toString (
              pkgs.writeShellScript "switch" ''
                set -euo pipefail
                repo=$(${pkgs.git}/bin/git rev-parse --show-toplevel)
                host=$(/bin/hostname -s)
                before=$(readlink -f /run/current-system)

                # Fetch the inputs as the user first: darwin-rebuild evaluates as root, without the
                # user's SSH agent (private inputs over git+ssh), and then finds them in the store.
                nix flake archive "$repo" "$@" >/dev/null

                log=$(mktemp -t darwin-switch-XXXXXX.log)
                echo "Journal : $log"

                sudo ${
                  inputs.nix-darwin.packages.${system}.darwin-rebuild
                }/bin/darwin-rebuild switch --flake "$repo#$host" "$@" 2>&1 | tee "$log"

                after=$(readlink -f /run/current-system)
                if [ "$before" != "$after" ]; then
                  echo "--- nvd diff ---"
                  ${pkgs.nvd}/bin/nvd diff "$before" "$after"
                else
                  echo "Pas de changement de génération."
                fi
              ''
            );
          };

          fmt = {
            type = "app";
            program = toString (
              pkgs.writeShellScript "fmt" ''
                set -euo pipefail
                repo=$(${pkgs.git}/bin/git rev-parse --show-toplevel)
                exec nix fmt "$repo"
              ''
            );
          };
        }
        // {
          check = {
            type = "app";
            program = toString (
              pkgs.writeShellScript "check" ''
                set -euo pipefail
                repo=$(${pkgs.git}/bin/git rev-parse --show-toplevel)
                ${
                  if checkOwnChecksOnly then
                    ''
                      # The checks keep their names at the repository's root; systemd-run is Linux only.
                      cap=()
                      if command -v systemd-run >/dev/null; then
                        cap=(systemd-run --user --scope -p MemoryMax=8G -p MemorySwapMax=2G)
                      fi
                      exec "''${cap[@]}" nix build --keep-going --no-link ${
                        lib.concatMapStringsSep " " (name: ''"$repo#checks.${system}.${name}"'') (
                          lib.attrNames config.checks
                        )
                      } "$@"
                    ''
                  else
                    ''exec nix flake check "$repo" "$@"''
                }
              ''
            );
          };
        };
    };
}
