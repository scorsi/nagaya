# Packages, devShell and the fuzz app for every system (0022); the checks and formatting are
# dandori targets.
{ inputs, ... }:
{
  perSystem =
    {
      pkgs,
      lib,
      system,
      ...
    }:
    let
      # Not `_module.args.pkgs`: the root flake's perSystem is shared by every product.
      kpkgs = import inputs.nixpkgs {
        inherit system;
        overlays = [ inputs.self.overlays.kekkai ];
      };
      # `nix run ..#kekkai-fuzz -- <target> <seconds>` (ADR 0020): fuzzing by hand, from kekkai's root,
      # with the devShell's stable toolchain, hence no sanitizer; findings land in fuzz/corpus.
      fuzz = pkgs.writeShellApplication {
        name = "kekkai-fuzz";
        runtimeInputs = with pkgs; [
          cargo
          rustc
          cargo-fuzz
        ];
        text = ''
          if [ "$#" -ne 2 ]; then
            echo "usage: nix run ..#kekkai-fuzz -- <outer_header|tlv_list|inner_message|node_config|lighthouse_config|relay_config|firewall> <seconds>" >&2
            exit 2
          fi
          exec cargo fuzz run --fuzz-dir kekkai-fuzz --sanitizer none "$1" -- -max_total_time="$2"
        '';
      };
    in
    {
      packages = {
        inherit (kpkgs)
          kekkai-node
          kekkai-lighthouse
          kekkai-relay
          kekkai
          ;
      };

      apps.kekkai-fuzz = {
        type = "app";
        program = lib.getExe fuzz;
        meta.description = "cargo fuzz run <target> <seconds> on the parsers (ADR 0020)";
      };

      devShells.kekkai = pkgs.mkShellNoCC {
        packages = with pkgs; [
          cargo
          rustc
          rust-analyzer
          clippy
          rustfmt
          cargo-fuzz
          buf
          protobuf
          nushell
        ];
      };
    };
}
