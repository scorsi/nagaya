{ pkgs, ... }:
let
  assets = import ./assets.nix { inherit pkgs; };
in
{
  ca = "${assets.certs}/ca.pem";
  certs = "${assets.certs}";
  testkit = "${pkgs.genkan-testkit}/bin/genkan-testkit";
  version = pkgs.genkan-server.version;
}
