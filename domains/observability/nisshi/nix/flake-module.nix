# nisshi's outputs in the root flake (nagaya ADR 0003): the package and module, and what the other
# products read (the validator, the fixtures, the protos); the checks and formatting are dandori
# targets.
{ inputs, ... }:
let
  self = inputs.self;
in
{
  flake = {
    lib.nisshi = {
      # Path of the nisshi binary per system, for other products' tests (ADR 0004):
      # `journalctl -u <unit> -o cat | ${lib.nisshi.validateLogs.${system}} validate --logs`.
      validateLogs = builtins.mapAttrs (_: p: "${p.nisshi}/bin/nisshi") self.packages;
      # fixtures/logs (ADR 0004) and fixtures/delivery (ADR 0012).
      fixtures = ../fixtures;
      # The wire protos, for the products that compile them (hikyaku).
      proto = ../proto;
    };

    nixosModules.nisshi = import ./modules/module.nix self;
  };

  perSystem =
    { pkgs, ... }:
    let
      craneLib = inputs.crane.mkLib pkgs;
      nisshi = pkgs.callPackage ./package.nix { inherit craneLib; };
    in
    {
      packages = { inherit nisshi; };

      devShells.nisshi = pkgs.mkShellNoCC {
        packages = with pkgs; [
          cargo
          rustc
          rust-analyzer
          clippy
          rustfmt
          buf
          protobuf
          jq
          zstd
        ];
        PROTOC = "${pkgs.protobuf}/bin/protoc";
      };
    };
}
