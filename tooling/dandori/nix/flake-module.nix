# dandori's outputs in the root flake (nagaya ADR 0003).
{ inputs, lib, ... }:
let
  self = inputs.self;

  # Only what the Go build reads: editing the docs, the rules or the Nix files doesn't rebuild
  # the binary.
  src = lib.fileset.toSource {
    root = ../.;
    fileset = lib.fileset.unions [
      ../go.mod
      ../go.sum
      ../dandori-driver/lua # embedded in dandori-driver
      (lib.fileset.fileFilter (f: f.hasExt "go") ../.)
    ];
  };

  # What dandori reads to describe itself: its BUILD files, its rules and the sources they
  # declare.
  graphSrc = lib.fileset.toSource {
    root = ../.;
    fileset = lib.fileset.unions [
      ../go.mod
      ../go.sum
      ../rules
      ../dandori-driver/lua
      (lib.fileset.fileFilter (f: f.name == "BUILD" || f.hasExt "go") ../.)
    ];
  };
in
{
  perSystem =
    { pkgs, ... }:
    {
      packages.dandori = pkgs.callPackage ./package.nix { inherit src; };

      # The package's check phase runs `go vet` and `go test`. `graph` loads dandori's own BUILD
      # files, as //dandori in a repository of its own, and checks they are formatted.
      checks = {
        dandori = self.packages.${pkgs.stdenv.hostPlatform.system}.dandori;
        dandori-graph =
          pkgs.runCommand "dandori-graph"
            {
              nativeBuildInputs = [
                self.packages.${pkgs.stdenv.hostPlatform.system}.dandori
                pkgs.git
              ];
            }
            ''
              mkdir -p repo/dandori && cd repo
              cp -r ${graphSrc}/. dandori/ && chmod -R u+w dandori
              git init -q && git add -A
              dandori fmt --check
              [ "$(dandori query deps //dandori/dandori-cli:dandori | tr '\n' ' ')" = "//dandori/dandori-graph:dandori-graph //dandori/dandori-nixgen:dandori-nixgen //dandori/dandori-rust:dandori-rust //dandori:mod " ]
              [ "$(dandori query owner dandori/dandori-graph/load.go | tr '\n' ' ')" = "//dandori/dandori-graph:dandori-graph //dandori/dandori-graph:dandori-graph-fmt " ]
              touch $out
            '';
      };

      devShells.dandori = pkgs.mkShellNoCC {
        packages = [
          pkgs.go
          pkgs.gopls
        ];
      };
    };
}
