{ pkgs, ... }:
let
  assets = import ./assets.nix { inherit pkgs; };
in
{
  ca = "${assets.certs}/ca.pem";
  certs = "${assets.certs}";
  probe = "${assets.probe}/bin/h2c-probe";
  version = pkgs.genkan-server.version;
}
