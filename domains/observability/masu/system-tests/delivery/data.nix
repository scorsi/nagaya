{ pkgs, lib, ... }:
(import ../common.nix { inherit pkgs lib; }).data
// {
  scenarios = lib.attrNames (builtins.readDir ../../fixtures/delivery);
}
