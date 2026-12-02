{
  description = "yagura — observability UI";
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-26.05-darwin";
  # Test-only: node-state integration verifies the public status contracts against real stores.
  inputs.masu = {
    url = "path:../masu";
    inputs.nixpkgs.follows = "nixpkgs";
  };
  inputs.nisshi = {
    url = "path:../nisshi";
    inputs.nixpkgs.follows = "nixpkgs";
  };
  outputs =
    {
      self,
      nixpkgs,
      masu,
      nisshi,
    }:
    let
      systems = [
        "aarch64-darwin"
        "aarch64-linux"
        "x86_64-linux"
      ];
      eachSystem = nixpkgs.lib.genAttrs systems;
    in
    {
      packages = eachSystem (
        system:
        let
          pkgs = import nixpkgs { inherit system; };
        in
        rec {
          yagura = pkgs.callPackage ./nix/package.nix { };
          default = yagura;
        }
      );
      nixosModules.default = { lib, pkgs, ... }: {
        imports = [ ./nix/module.nix ];
        services.yagura.package = lib.mkDefault self.packages.${pkgs.stdenv.hostPlatform.system}.yagura;
      };
      checks = eachSystem (
        system:
        let
          pkgs = import nixpkgs { inherit system; };
          moduleEval = nixpkgs.lib.nixosSystem {
            modules = [
              self.nixosModules.default
              {
                nixpkgs.hostPlatform = if pkgs.stdenv.hostPlatform.isLinux then system else "aarch64-linux";
                boot.loader.grub.enable = false;
                fileSystems."/" = {
                  device = "none";
                  fsType = "tmpfs";
                };
                system.stateVersion = "26.05";
                services.yagura = {
                  enable = true;
                  origin = "https://yagura.example.test";
                  masu = {
                    url = "https://masu.example.test";
                    tokenFile = "/run/secrets/masu";
                  };
                  nisshi = {
                    url = "https://nisshi.example.test";
                    tokenFile = "/run/secrets/nisshi";
                  };
                };
              }
            ];
          };
        in
        {
          module-eval = pkgs.writeText "yagura-module-eval" (
            builtins.unsafeDiscardStringContext moduleEval.config.system.build.toplevel.drvPath
          );
          package = self.packages.${system}.yagura;
        }
        // nixpkgs.lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
          vm-node-state = import ./nix/tests/node-state.nix {
            inherit
              pkgs
              self
              masu
              nisshi
              ;
          };
        }
      );
      devShells = eachSystem (
        system:
        let
          pkgs = import nixpkgs { inherit system; };
        in
        {
          default = pkgs.mkShell {
            packages = [
              pkgs.nodejs_24
              pkgs.pnpm
              pkgs.openssl
            ];
          };
        }
      );
    };
}
