{ pkgs, lib }:
{
  machine = import ../node.nix { inherit pkgs lib; } 400;
}
