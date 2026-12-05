# oroshi's outputs in the root flake (nagaya ADR 0003): the package, the dev shell and the
# NixOS module; the checks and the formatting are dandori targets.
{ inputs, ... }:
{
  flake.nixosModules.oroshi = import ./modules/module.nix inputs.self;

  perSystem =
    { pkgs, ... }:
    let
      craneLib = inputs.crane.mkLib pkgs;
      oroshi-server = pkgs.callPackage ./package.nix { inherit craneLib; };
    in
    {
      packages = {
        inherit oroshi-server;
        oroshi = oroshi-server;
      };

      devShells.oroshi = pkgs.mkShell {
        packages = with pkgs; [
          cargo
          rustc
          rust-analyzer
          clippy
          rustfmt
          sqlite
          nix
        ];
      };
    };
}
