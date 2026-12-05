# The values of shared/private/ (git-crypt encrypted), each file read only when one of its options
# is: the root flake's import-tree skips private/, so everything but the hosts evaluates without
# the key. A private file is a module; a new option it sets must be added here.
args:
let
  value =
    file:
    let
      m = import file;
    in
    if builtins.isFunction m then m args else m;
  endpoints = (value ./private/endpoints.nix).sekkeizu;
  keys = value ./private/keys.nix;
  public = (value ./private/public.nix).sekkeizu;
  observability = (value ./private/observability.nix).sekkeizu;
in
{
  kiso.owner.sshKeys = keys.kiso.owner.sshKeys;
  sekkeizu = {
    inherit (endpoints)
      bridgeAddresses
      domain
      lanAddresses
      services
      ;
    inherit (keys.sekkeizu) azukariOffsiteKey backupPullKey;
    inherit (public) acmeAccounts publicAddresses publicZones;
    inherit (observability) observability;
  };
}
