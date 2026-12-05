# kajiba exports NixOS and Darwin modules for the deployment repository (0015).
{
  flake = {
    nixosModules = {
      kajiba-server = ./nixosModules/server.nix;
      kajiba-runner = ./nixosModules/runner.nix;
    };
    darwinModules.kajiba-runner = ./darwinModules/runner.nix;
  };
}
