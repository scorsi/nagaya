# M2, ADR 0006: one agent through four configurations (specialisations, switched in place, so a
# VM): an unknown token (401: counter grows with the 5-minute retry, nothing stored, data still
# spooled), another node's token (400 node-mismatch, nothing stored), a `ca_file` pinned to
# another certificate (no request reaches the stores, `error` event), then the right token:
# everything spooled meanwhile is delivered. Ported from nix/tests/auth.nix.
{ pkgs, lib }:
let
  common = import ../common/common.nix { inherit pkgs lib; };
  with' = token: caFile: {
    services.hikyaku = lib.genAttrs [ "masu" "nisshi" ] (_: {
      tokenFile = lib.mkForce (common.tokenFile token);
      caFile = lib.mkForce caFile;
    });
  };
in
{
  machine = {
    imports = [ (common.agent { token = "unknown"; }) ];
    specialisation = {
      othernode.configuration = with' "nodeB" "${common.certs}/ca.pem";
      wrongca.configuration = with' "nodeA" "${common.certs}/other.pem";
      good.configuration = with' "nodeA" "${common.certs}/ca.pem";
    };
  };
  store = {
    imports = [ common.store ];
    virtualisation.memorySize = 2048;
    virtualisation.diskSize = 4096;
  };
}
