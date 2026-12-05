# nuri's outputs in the root flake (nagaya ADR 0003).
{ inputs, ... }:
let
  generator =
    pkgs:
    pkgs.runCommand "nuri-generate" { nativeBuildInputs = [ pkgs.nim ]; } ''
      mkdir -p $out/bin
      # Nim derives the module name from the file name, which must not start with a store hash.
      cp ${../generate.nim} generate.nim
      nim c --hints:off --nimcache:$TMPDIR/nimcache -o:$out/bin/nuri-generate generate.nim
    '';
in
{
  # What consumers read: a base24 scheme, e.g. `stylix.base16Scheme = inputs.self.lib.nuri.schemes.yukiyo`.
  flake.lib.nuri.schemes.yukiyo = ../yukiyo.yaml;

  perSystem =
    { pkgs, ... }:
    {
      packages.nuri = generator pkgs;

      # The committed YAML is exactly what the generator gives for yukiyo.json: no hand edits.
      checks.nuri-yukiyo = pkgs.runCommand "yukiyo-up-to-date" { } ''
        ${generator pkgs}/bin/nuri-generate ${../yukiyo.json} 2>/dev/null | diff -u ${../yukiyo.yaml} - && touch $out
      '';

      # `nix run` in a clone: regenerates yukiyo.yaml after editing yukiyo.json.
      apps.nuri = {
        type = "app";
        program = toString (
          pkgs.writeShellScript "nuri-regenerate" "${generator pkgs}/bin/nuri-generate yukiyo.json > yukiyo.yaml"
        );
      };
    };
}
