{
  description = "nuri (塗り, the finishing coat) — Yukiyo, the owner's colour palette, generated from OKLCH parameters";

  # Same branch as sekkeizu, which makes this input follow its own nixpkgs anyway.
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-26.05-darwin";

  outputs =
    { nixpkgs, ... }:
    let
      forAllSystems =
        f:
        nixpkgs.lib.genAttrs [ "aarch64-darwin" "aarch64-linux" "x86_64-linux" ] (
          s: f nixpkgs.legacyPackages.${s}
        );
      generator =
        pkgs:
        pkgs.runCommand "nuri-generate" { nativeBuildInputs = [ pkgs.nim ]; } ''
          mkdir -p $out/bin
          # Nim derives the module name from the file name, which must not start with a store hash.
          cp ${./generate.nim} generate.nim
          nim c --hints:off --nimcache:$TMPDIR/nimcache -o:$out/bin/nuri-generate generate.nim
        '';
    in
    {
      # What consumers read: a base24 scheme, e.g. `stylix.base16Scheme = inputs.scorsi-nuri.schemes.yukiyo;`.
      schemes.yukiyo = ./yukiyo.yaml;

      packages = forAllSystems (pkgs: {
        default = generator pkgs;
      });

      # The committed YAML is exactly what the generator gives for yukiyo.json: no hand edits.
      checks = forAllSystems (pkgs: {
        yukiyo = pkgs.runCommand "yukiyo-up-to-date" { } ''
          ${generator pkgs}/bin/nuri-generate ${./yukiyo.json} 2>/dev/null | diff -u ${./yukiyo.yaml} - && touch $out
        '';
      });

      # `nix run` in a clone: regenerates yukiyo.yaml after editing yukiyo.json.
      apps = forAllSystems (pkgs: {
        default = {
          type = "app";
          program = toString (
            pkgs.writeShellScript "nuri-regenerate" "${generator pkgs}/bin/nuri-generate yukiyo.json > yukiyo.yaml"
          );
        };
      });

      formatter = forAllSystems (pkgs: pkgs.nixfmt-tree);
    };
}
