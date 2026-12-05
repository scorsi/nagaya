# yagura's outputs in the root flake (nagaya ADR 0003). masu and nisshi are still sub-flakes,
# read through `inputs` by the node-state test.
{ inputs, lib, ... }:
{
  flake.nixosModules.yagura =
    { pkgs, ... }:
    {
      imports = [ ./module.nix ];
      services.yagura.package =
        lib.mkDefault
          inputs.self.packages.${pkgs.stdenv.hostPlatform.system}.yagura;
    };

  perSystem =
    {
      pkgs,
      system,
      ...
    }:
    let
      yagura = pkgs.callPackage ./package.nix { };
      moduleEval = inputs.nixpkgs.lib.nixosSystem {
        modules = [
          inputs.self.nixosModules.yagura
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
      packages.yagura = yagura;

      checks = {
        yagura-module-eval = pkgs.writeText "yagura-module-eval" (
          builtins.unsafeDiscardStringContext moduleEval.config.system.build.toplevel.drvPath
        );
        yagura-package = yagura;
      }
      // lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
        yagura-vm-node-state = import ./tests/node-state.nix {
          inherit pkgs;
          self = inputs.self;
          # nisshi's `lib`, from the root flake now.
          nisshi = inputs.self.lib.nisshi;
          masu = inputs.self.lib.masu;
        };
      };

      devShells.yagura = pkgs.mkShell {
        packages = [
          pkgs.nodejs_24
          pkgs.pnpm
          pkgs.openssl
        ];
      };
    };
}
