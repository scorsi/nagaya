# The oroshi module for the system tests' machines: its default package is the test's
# oroshi-server (a dep of every test), as the flake's would be.
pkgs:
import ../../nix/modules/module.nix {
  packages.${pkgs.stdenv.hostPlatform.system} = { inherit (pkgs) oroshi-server; };
}
