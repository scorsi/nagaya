# Packages, devShell and formatter for every system; the checks are dandori targets (BUILD).
{ inputs, ... }:
{
  perSystem =
    { pkgs, ... }:
    let
      hikyaku = pkgs.callPackage ./package.nix {
        craneLib = inputs.crane.mkLib pkgs;
      };
    in
    {
      packages = {
        inherit hikyaku;
        default = hikyaku;
      };

      # cargo needs `dandori gen` first (the stores' generated protos, src/pb.rs).
      devShells.default = pkgs.mkShellNoCC {
        packages = with pkgs; [
          cargo
          rustc
          rust-analyzer
          clippy
          rustfmt
          jq
        ];
      };

      # Checked by dandori's -fmt targets, not by a flake check.
      treefmt = {
        flakeCheck = false;
        projectRootFile = "flake.nix";
        # hikyaku alone, not `self`: the whole repository.
        projectRoot = ../.;
        programs = {
          rustfmt.enable = true;
          nixfmt.enable = true;
        };
        settings.excludes = [
          "target/**"
          "fixtures/**"
        ];
      };
    };
}
