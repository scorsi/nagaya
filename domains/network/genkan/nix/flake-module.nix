# genkan's outputs in the root flake (nagaya ADR 0003).
{ inputs, lib, ... }:
let
  self = inputs.self;
  pkgsFor = system: inputs.nixpkgs.legacyPackages.${system};

  # Only what the Go build reads: editing the docs or the Nix files doesn't rebuild the binary.
  src = lib.fileset.toSource {
    root = ../.;
    fileset = lib.fileset.unions [
      ../VERSION
      ../go.mod
      (lib.fileset.maybeMissing ../go.sum)
      (lib.fileset.fileFilter (f: f.hasExt "go") ../.)
    ];
  };
in
{
  flake.nixosModules.genkan = import ./module.nix self;

  perSystem =
    { system, ... }:
    let
      pkgs = pkgsFor system;
      genkan = pkgs.callPackage ./package.nix { inherit src; };
    in
    {
      packages.genkan = genkan;

      devShells.genkan = pkgs.mkShellNoCC {
        packages = [
          pkgs.go
          pkgs.gopls
        ];
      };
    };
}
