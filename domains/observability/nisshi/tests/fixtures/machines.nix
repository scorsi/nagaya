{ pkgs, lib }:
{
  machine = import ../common/node.nix { inherit pkgs lib; } 400;
}
