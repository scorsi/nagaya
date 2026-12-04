# OpenCode CLI, through home-manager's module. Its package comes from nixpkgs-unstable: the 26.05
# branch lags upstream by a major version (1.x against 2.x).
{ inputs, ... }:
{
  flake.modules.homeManager.opencode =
    { pkgs, ... }:
    {
      programs.opencode = {
        enable = true;
        package = inputs.nixpkgs-unstable.legacyPackages.${pkgs.stdenv.hostPlatform.system}.opencode;
      };
    };
}
