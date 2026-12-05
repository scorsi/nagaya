# The values of shared/private/ (git-crypt encrypted), each file read only when one of its options
# is: the root flake's import-tree skips private/, so everything but the hosts evaluates without
# the key. Wired option by option: the module system reads a value set on a group of options to
# dispatch it. A private file is a module; a new option it sets must be added here.
args:
let
  value =
    file:
    let
      m = import file;
    in
    if builtins.isFunction m then m args else m;
  endpoints = (value ./private/endpoints.nix).platform;
  keys = value ./private/keys.nix;
  public = (value ./private/public.nix).platform;
  observability = (value ./private/observability.nix).platform;
in
{
  platform.owner.sshKeys = keys.platform.owner.sshKeys;
  platform = {
    inherit (endpoints)
      bridgeAddresses
      domain
      lanAddresses
      services
      ;
    inherit (keys.platform) azukariOffsiteKey backupPullKey;
    inherit (public) acmeAccounts publicAddresses publicZones;
    observability = { inherit (observability.observability) agents stores tokenHashes; };
  };
}
