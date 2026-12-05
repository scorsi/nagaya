# kanna's outputs in the root flake (nagaya ADR 0003).
{ inputs, lib, ... }:
let
  # Only what Neovim reads: editing the README or the Nix files doesn't change the config's store path.
  configDir = lib.fileset.toSource {
    root = ../.;
    fileset = lib.fileset.unions [
      ../init.lua
      ../lua
      ../lazy-lock.json
    ];
  };
in
{
  flake.homeModules.kanna = import ./home-module.nix { inherit configDir; };

  perSystem =
    { pkgs, ... }:
    {
      packages.kanna = pkgs.callPackage ./package.nix { luaConfig = configDir; };

      devShells.kanna = pkgs.mkShellNoCC { packages = import ./dev-tools.nix pkgs; };
    };
}
