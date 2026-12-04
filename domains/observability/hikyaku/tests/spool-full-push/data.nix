# What the script reads with dandori.data(): the test CA's path (common.nix).
{ pkgs, lib, ... }:
{
  ca = "${(import ../common/common.nix { inherit pkgs lib; }).certs}/ca.pem";
}
