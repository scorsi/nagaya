# nixosModules.hikyaku and darwinModules.hikyaku (ADR 0007): `services.hikyaku` on both.
{ inputs, ... }:
{
  flake = {
    nixosModules.hikyaku = import ./modules/nixos.nix inputs.self;
    darwinModules.hikyaku = import ./modules/darwin.nix inputs.self;
  };
}
