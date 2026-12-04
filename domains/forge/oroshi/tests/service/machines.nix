# O0 task 8: the live service contract of ADRs 0011 and 0012, as a dandori system test (dandori
# ADR 0007), ported from nix/test-service.nix.
{ pkgs, lib }:
{
  machine = {
    imports = [ (import ../common/oroshi.nix pkgs) ];
    services.oroshi = {
      enable = true;
      stateDir = "/var/lib/oroshi";
      metrics.listen = "127.0.0.1:9000";
      storage.maxBytes = 1073741824;
    };
    environment.systemPackages = [
      pkgs.curl
      # The log and metric validators (ADR 0012).
      pkgs.nisshi
      pkgs.masu
    ];
  };
}
