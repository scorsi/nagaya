# masu's outputs in the root flake (nagaya ADR 0003): the package, its overlay and module, and what
# the other products read (the validator, the fixtures, the protos); the checks and formatting are
# dandori targets.
{
  inputs,
  config,
  lib,
  ...
}:
let
  self = inputs.self;
in
{
  flake = {
    overlays.masu = final: _prev: {
      masu = final.callPackage ./package.nix { craneLib = inputs.crane.mkLib final; };
    };

    # The full `services.masu` of milestone M1 (nix/modules/module.nix).
    nixosModules.masu =
      { pkgs, ... }:
      {
        imports = [ ./modules/module.nix ];
        # Usable without the overlay.
        services.masu.package = lib.mkDefault self.packages.${pkgs.stdenv.hostPlatform.system}.masu;
      };

    lib.masu = {
      # Path of the `masu` binary, per system, for other products' tests:
      # `${lib.masu.validateMetrics.${system}} validate --metrics http://127.0.0.1:<port>/metrics`.
      validateMetrics = lib.genAttrs config.systems (system: lib.getExe self.packages.${system}.masu);
      # The published rules (ADR 0009): records/records.ndjson, metrics/{valid,invalid}.
      fixtures = ../fixtures;
      # The wire protos, for the products that compile them (hikyaku).
      proto = ../proto;
    };
  };

  perSystem =
    {
      pkgs,
      system,
      ...
    }:
    let
      # Not `_module.args.pkgs`: the root flake's perSystem is shared by every product.
      kpkgs = import inputs.nixpkgs {
        inherit system;
        overlays = [ self.overlays.masu ];
      };
    in
    {
      packages = { inherit (kpkgs) masu; };

      devShells.masu = pkgs.mkShellNoCC {
        packages = with pkgs; [
          cargo
          openssl
          rustc
          rust-analyzer
          clippy
          rustfmt
          buf
          protobuf
        ];
      };
    };
}
