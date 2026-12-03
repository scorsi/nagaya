# Packages, devShell and formatter for every system (0022); the checks are dandori targets.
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
          exec cargo fuzz run --sanitizer none "$1" -- -max_total_time="$2"
        '';
      };
    in
    {
      _module.args.pkgs = import inputs.nixpkgs {
        inherit system;
        overlays = [ inputs.self.overlays.default ];
      };

      packages = {
        inherit (pkgs)
          kekkai-node
          kekkai-lighthouse
          kekkai-relay
          kekkai
          ;
      };

      apps.fuzz = {
        type = "app";
        program = lib.getExe fuzz;
        meta.description = "cargo fuzz run <target> <seconds> on the parsers (ADR 0020)";
      };

      devShells.default = pkgs.mkShellNoCC {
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
        PROTOC = "${pkgs.protobuf}/bin/protoc";
      };

      # Checked by dandori's -fmt targets, not by a flake check.
      treefmt = {
        flakeCheck = false;
        projectRootFile = "flake.nix";
        # kekkai alone, not `self`: the whole repository, so the check would follow every commit.
        projectRoot = ../.;
        programs = {
          rustfmt.enable = true;
          nixfmt.enable = true;
        };
        settings.excludes = [
          "target/**"
          "Cargo.lock"
          "LICENSE"
        ];
      };
    };
}
