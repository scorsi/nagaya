# Packages and devShell for every system; the checks and formatting are dandori targets (BUILD).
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
      packages = { inherit hikyaku; };

      # cargo needs `dandori gen` first (the stores' generated protos, src/pb.rs).
      devShells.hikyaku = pkgs.mkShellNoCC {
        packages = with pkgs; [
          cargo
          rustc
          rust-analyzer
          clippy
          rustfmt
          jq
        ];
      };
    };
}
