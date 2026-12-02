# tools/checks-drv.nu's evaluation (--impure, arguments in the environment): the check names of
# CHECKS_PRODUCT in the flake CHECKS_URL, or, given CHECKS_NAMES (a JSON list), their drvPaths
# under the names the root flake re-exports them as (flake.nix's `rename`).
let
  url = builtins.getEnv "CHECKS_URL";
  product = builtins.getEnv "CHECKS_PRODUCT";
  names = builtins.getEnv "CHECKS_NAMES";
  flake = builtins.getFlake url;
  inherit (flake.inputs.nixpkgs) lib;
  checks = flake.inputs.${product}.checks.x86_64-linux or { };
  rename =
    n:
    if product == "sekkeizu" || lib.hasPrefix product n then
      n
    else if n == "default" then
      product
    else
      "${product}-${n}";
in
if names == "" then
  builtins.attrNames checks
else
  lib.mapAttrs' (n: v: lib.nameValuePair (rename n) v.drvPath) (
    lib.getAttrs (builtins.fromJSON names) checks
  )
