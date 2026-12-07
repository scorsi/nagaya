{ pkgs, ... }:
let
  assets = import ./assets.nix { inherit pkgs; };
in
{
  ca = "${assets.certs}/ca.pem";
  testkit = "${pkgs.genkan-testkit}/bin/genkan-testkit";
  edgeIP = "192.168.1.1";
  homelabIP = "192.168.1.2";
  clientIP = "192.168.1.3";
}
