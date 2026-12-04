# overlays.default (0022): the packages, so modules can use `mkPackageOption pkgs`.
{ inputs, ... }:
{
  flake.overlays.default =
    final: _prev:
    let
      craneLib = inputs.crane.mkLib final;
      rust = pname: args: final.callPackage ./packages/rust-bin.nix ({ inherit craneLib pname; } // args);
    in
    {
      kekkai-node = rust "kekkai-node" { };
      kekkai-lighthouse = rust "kekkai-lighthouse" { };
      kekkai-relay = rust "kekkai-relay" { };
      kekkai = rust "kekkai" { crate = "kekkai-cli"; };
      # The system tests' tools (ADR 0035), for the tests only.
      kekkai-testkit = rust "kekkai-testkit" { };
    };
}
